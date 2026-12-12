'use strict';

/**
 * Spotifin Cast receiver. It speaks the Jellyfin receiver command protocol
 * the app already sends (PlayNow, PlayLast, NextTrack, Seek, SetRepeatMode)
 * and plays direct Jellyfin streams from a native Cast queue, so the next
 * track preloads and playback starts without the Jellyfin receiver's probes.
 */
(function () {
  var NAMESPACE = 'urn:x-cast:com.connectsdk';
  var PRELOAD_SECONDS = 20;
  var PROGRESS_INTERVAL_MS = 10000;

  var framework = cast.framework;
  var messages = framework.messages;
  var context = framework.CastReceiverContext.getInstance();
  var player = context.getPlayerManager();

  var server = null;

  function reportReceiverError(event, detail) {
    try {
      var text = JSON.stringify({ event: event, detail: detail }).replace(/(api_key|ApiKey)=[^&"]+/g, '$1=…');
      fetch('/api/log', { method: 'POST', headers: { 'Content-Type': 'text/plain' }, body: text });
    } catch (_) {}
  }
  var repeatMode = messages.RepeatMode.REPEAT_OFF;
  var reported = null;
  var lastProgressAt = 0;

  // ---------------------------------------------------------------------------
  // Commands from the app

  var commands = {
    PlayNow: playNow,
    PlayLast: playLast,
    PlayNext: playLast,
    NextTrack: function () {
      jump(1);
    },
    PreviousTrack: function () {
      jump(-1);
    },
    Seek: function (options) {
      player.seek(Number(options.position) || 0);
    },
    SetRepeatMode: function (options) {
      setRepeatMode(options.RepeatMode);
    },
    Pause: function () {
      player.pause();
    },
    Unpause: function () {
      player.play();
    },
    Stop: function () {
      player.stop();
    },
  };

  function onCommand(event) {
    var data = typeof event.data === 'string' ? JSON.parse(event.data) : event.data;
    if (!data || !data.command || !data.serverAddress || !data.accessToken) return;
    useServer(data);
    var handler = commands[data.command];
    if (handler) handler(data.options || {});
  }

  function useServer(credentials) {
    if (server && server.sameAs(credentials)) return;
    server = new SpotifinJellyfin.Server(credentials);
  }

  function playNow(options) {
    var ids = itemIds(options);
    if (!ids.length) return;
    var startId = ids[Math.min(Number(options.startIndex) || 0, ids.length - 1)];
    var startSeconds = (Number(options.startPositionTicks) || 0) / 10000000;
    queueItemsFor(ids).then(function (items) {
      if (!items.length) return broadcastError('NoCompatibleStream');
      var startIndex = Math.max(0, indexOfItem(items, startId));
      return player.load(loadRequest(items, startIndex, startSeconds));
    }).catch(onLoadFailure);
  }

  function playLast(options) {
    var ids = itemIds(options);
    if (!ids.length) return;
    if (!player.getQueueManager().getItems().length) return playNow(options);
    queueItemsFor(ids).then(function (items) {
      if (items.length) player.getQueueManager().insertItems(items);
    }).catch(onLoadFailure);
  }

  function jump(offset) {
    var request = new messages.QueueUpdateRequestData();
    request.type = messages.MessageType.QUEUE_UPDATE;
    request.jump = offset;
    player.sendLocalMediaRequest(request);
  }

  function setRepeatMode(jellyfinMode) {
    repeatMode = {
      RepeatAll: messages.RepeatMode.REPEAT_ALL,
      RepeatOne: messages.RepeatMode.REPEAT_SINGLE,
    }[jellyfinMode] || messages.RepeatMode.REPEAT_OFF;
    if (!player.getQueueManager().getItems().length) return;
    var request = new messages.QueueUpdateRequestData();
    request.type = messages.MessageType.QUEUE_UPDATE;
    request.repeatMode = repeatMode;
    player.sendLocalMediaRequest(request);
  }

  function itemIds(options) {
    return (options.items || [])
      .map(function (item) {
        return item && item.Id;
      })
      .filter(Boolean);
  }

  // ---------------------------------------------------------------------------
  // Queue building

  function queueItemsFor(ids) {
    return server.items(ids).then(function (items) {
      return items.map(queueItemFor);
    });
  }

  function queueItemFor(item) {
    var media = new messages.MediaInformation();
    media.contentId = item.Id;
    media.contentUrl = server.streamUrl(item);
    media.contentType = SpotifinJellyfin.contentTypeOf(item);
    media.streamType = messages.StreamType.BUFFERED;
    if (item.RunTimeTicks) media.duration = item.RunTimeTicks / 10000000;
    media.customData = { itemId: item.Id };
    media.metadata = metadataFor(item);
    var queueItem = new messages.QueueItem();
    queueItem.media = media;
    queueItem.autoplay = true;
    queueItem.preloadTime = PRELOAD_SECONDS;
    return queueItem;
  }

  function metadataFor(item) {
    var metadata = new messages.MusicTrackMediaMetadata();
    metadata.title = item.Name;
    metadata.artist = (item.Artists || []).join(', ') || item.AlbumArtist;
    metadata.albumArtist = item.AlbumArtist;
    metadata.albumName = item.Album;
    var image = server.imageUrl(item);
    if (image) metadata.images = [new messages.Image(image)];
    return metadata;
  }

  function loadRequest(items, startIndex, startSeconds) {
    var queue = new messages.QueueData();
    queue.items = items;
    queue.startIndex = startIndex;
    queue.repeatMode = repeatMode;
    var request = new messages.LoadRequestData();
    request.queueData = queue;
    request.media = items[startIndex].media;
    request.autoplay = true;
    request.currentTime = startSeconds;
    return request;
  }

  function indexOfItem(items, id) {
    for (var i = 0; i < items.length; i++) {
      if (items[i].media.contentId === id) return i;
    }
    return -1;
  }

  // ---------------------------------------------------------------------------
  // Errors back to the app (sender maps these types to messages)

  function onLoadFailure(error) {
    reportReceiverError('loadFailure', { message: String(error), stack: error && error.stack });
    var unreachable = error instanceof TypeError || /Jellyfin answered/.test(String(error));
    broadcast(unreachable ? { type: 'connectionerror' } : playbackError('NoCompatibleStream'));
  }

  function broadcastError(code) {
    broadcast(playbackError(code));
  }

  function playbackError(code) {
    return { type: 'playbackerror', message: code };
  }

  function broadcast(message) {
    try {
      context.sendCustomMessage(NAMESPACE, undefined, message);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Playback reports to Jellyfin

  function currentItemId() {
    var media = player.getMediaInformation();
    return media && media.customData ? media.customData.itemId : null;
  }

  function stateFor(itemId, eventName) {
    return {
      itemId: itemId,
      playSessionId: reported ? reported.playSessionId : null,
      seconds: player.getCurrentTimeSec() || 0,
      paused: player.getPlayerState() === messages.PlayerState.PAUSED,
      eventName: eventName,
    };
  }

  function reportStart() {
    var itemId = currentItemId();
    if (!server || !itemId || (reported && reported.itemId === itemId)) return;
    reportStop();
    reported = { itemId: itemId, playSessionId: itemId + '-' + Date.now() };
    lastProgressAt = Date.now();
    server.report('start', stateFor(itemId, 'timeupdate'));
  }

  function reportProgress(eventName) {
    if (!server || !reported) return;
    lastProgressAt = Date.now();
    server.report('progress', stateFor(reported.itemId, eventName));
  }

  function reportStop(finishedSeconds) {
    if (!server || !reported) return;
    var state = stateFor(reported.itemId, 'timeupdate');
    if (finishedSeconds !== undefined) state.seconds = finishedSeconds;
    server.report('stop', state);
    reported = null;
  }

  function onTimeUpdate() {
    if (Date.now() - lastProgressAt >= PROGRESS_INTERVAL_MS) reportProgress('timeupdate');
  }

  function onFinished(event) {
    var media = player.getMediaInformation();
    var ended = event && event.endedReason === framework.events.EndedReason.END_OF_STREAM;
    reportStop(ended && media && media.duration ? media.duration : undefined);
  }

  var events = framework.events.EventType;
  player.addEventListener(events.PLAYER_LOAD_COMPLETE, reportStart);
  player.addEventListener(events.PLAYING, function () {
    if (reported && reported.itemId === currentItemId()) reportProgress('unpause');
    else reportStart();
  });
  player.addEventListener(events.PAUSE, function () {
    reportProgress('pause');
  });
  player.addEventListener(events.SEEKED, function () {
    reportProgress('timeupdate');
  });
  player.addEventListener(events.TIME_UPDATE, onTimeUpdate);
  player.addEventListener(events.MEDIA_FINISHED, onFinished);
  player.addEventListener(events.ERROR, function (event) {
    var media = player.getMediaInformation();
    reportReceiverError('error', {
      detailedErrorCode: event.detailedErrorCode,
      reason: event.reason,
      error: event.error && (event.error.message || String(event.error)),
      contentType: media && media.contentType,
      url: media && media.contentUrl,
    });
    broadcastError('NoCompatibleStream');
  });

  player.setSupportedMediaCommands(
    messages.Command.ALL_BASIC_MEDIA |
      messages.Command.QUEUE_NEXT |
      messages.Command.QUEUE_PREV |
      messages.Command.SEEK,
  );

  context.addCustomMessageListener(NAMESPACE, onCommand);
  context.start({
    customNamespaces: (function () {
      var namespaces = {};
      namespaces[NAMESPACE] = framework.system.MessageType.JSON;
      return namespaces;
    })(),
    maxInactivity: 3600,
  });
})();

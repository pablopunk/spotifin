'use strict';

/**
 * Jellyfin access for the Spotifin Cast receiver: item lookup, direct stream
 * URLs and playback reports. The receiver owns reporting so history stays
 * correct while the phone sleeps.
 */
var SpotifinJellyfin = (function () {
  var ITEMS_PER_REQUEST = 100;
  var MAX_BITRATE = 120000000;
  var DIRECT_CONTAINERS =
    'mp3,aac,m4a|aac,m4b|aac,mp4|aac,flac,webma,webm|webma,wav,ogg,opus';
  var MIME_BY_CONTAINER = {
    mp3: 'audio/mpeg',
    aac: 'audio/aac',
    m4a: 'audio/mp4',
    m4b: 'audio/mp4',
    mp4: 'audio/mp4',
    flac: 'audio/flac',
    ogg: 'audio/ogg',
    oga: 'audio/ogg',
    opus: 'audio/ogg',
    webm: 'audio/webm',
    webma: 'audio/webm',
    wav: 'audio/wav',
  };
  var CAST_AUDIO_CODECS = ['mp3', 'aac', 'flac', 'opus', 'vorbis', 'pcm_s16le', 'pcm_s24le'];

  function receiverDeviceId() {
    var key = 'spotifin.cast.deviceId';
    var id = null;
    try {
      id = localStorage.getItem(key);
      if (!id) {
        id = 'spotifin-cast-' + Math.random().toString(36).slice(2, 12);
        localStorage.setItem(key, id);
      }
    } catch (_) {
      id = id || 'spotifin-cast';
    }
    return id;
  }

  function Server(credentials) {
    this.address = credentials.serverAddress.replace(/\/+$/, '');
    this.token = credentials.accessToken;
    this.userId = credentials.userId;
    this.deviceName = credentials.receiverName || 'Chromecast';
    this.deviceId = receiverDeviceId();
  }

  Server.prototype.sameAs = function (credentials) {
    return (
      this.address === credentials.serverAddress.replace(/\/+$/, '') &&
      this.token === credentials.accessToken
    );
  };

  Server.prototype.authorization = function () {
    return (
      'MediaBrowser Client="Spotifin Cast", Device="' +
      this.deviceName.replace(/"/g, '') +
      '", DeviceId="' +
      this.deviceId +
      '", Version="1.0.0", Token="' +
      this.token +
      '"'
    );
  };

  Server.prototype.request = function (method, path, body) {
    var init = {
      method: method,
      headers: { Authorization: this.authorization() },
    };
    if (body !== undefined) {
      init.headers['Content-Type'] = 'application/json';
      init.body = JSON.stringify(body);
    }
    return fetch(this.address + path, init).then(function (response) {
      if (!response.ok) throw new Error('Jellyfin answered ' + response.status);
      return response.status === 204 ? null : response.text().then(parseJson);
    });
  };

  function parseJson(text) {
    return text ? JSON.parse(text) : null;
  }

  /** Items in the order of [ids]; ids the server does not know are dropped. */
  Server.prototype.items = function (ids) {
    var server = this;
    var chunks = [];
    for (var i = 0; i < ids.length; i += ITEMS_PER_REQUEST) {
      chunks.push(ids.slice(i, i + ITEMS_PER_REQUEST));
    }
    return Promise.all(
      chunks.map(function (chunk) {
        return server.request(
          'GET',
          '/Items?Ids=' +
            chunk.join(',') +
            '&UserId=' +
            server.userId +
            '&Fields=MediaSources&EnableUserData=false&EnableImageTypes=Primary',
        );
      }),
    ).then(function (results) {
      var byId = {};
      results.forEach(function (result) {
        ((result && result.Items) || []).forEach(function (item) {
          byId[item.Id] = item;
        });
      });
      return ids
        .map(function (id) {
          return byId[id];
        })
        .filter(Boolean);
    });
  };

  Server.prototype.streamUrl = function (item) {
    return (
      this.address +
      '/Audio/' +
      item.Id +
      '/universal?UserId=' +
      this.userId +
      '&DeviceId=' +
      encodeURIComponent(this.deviceId) +
      '&MaxStreamingBitrate=' +
      MAX_BITRATE +
      '&Container=' +
      encodeURIComponent(DIRECT_CONTAINERS) +
      '&TranscodingContainer=mp3&TranscodingProtocol=http&AudioCodec=mp3' +
      '&EnableRedirection=true&EnableRemoteMedia=false&api_key=' +
      this.token
    );
  };

  /** What the universal endpoint will serve: the file itself or an mp3. */
  function contentTypeOf(item) {
    var source = (item.MediaSources || [])[0] || {};
    var container = String(source.Container || item.Container || '').split(',')[0];
    var audio = (source.MediaStreams || []).filter(function (stream) {
      return stream.Type === 'Audio';
    })[0];
    var codec = audio && audio.Codec ? audio.Codec.toLowerCase() : null;
    var mime = MIME_BY_CONTAINER[container.toLowerCase()];
    var playable = !codec || CAST_AUDIO_CODECS.indexOf(codec) >= 0;
    return mime && playable ? mime : 'audio/mpeg';
  }

  Server.prototype.imageUrl = function (item) {
    if (item.AlbumId && item.AlbumPrimaryImageTag) {
      return this.address + '/Items/' + item.AlbumId + '/Images/Primary?maxHeight=720&tag=' + item.AlbumPrimaryImageTag;
    }
    if (item.ImageTags && item.ImageTags.Primary) {
      return this.address + '/Items/' + item.Id + '/Images/Primary?maxHeight=720&tag=' + item.ImageTags.Primary;
    }
    return null;
  };

  Server.prototype.report = function (event, state) {
    var path = {
      start: '/Sessions/Playing',
      progress: '/Sessions/Playing/Progress',
      stop: '/Sessions/Playing/Stopped',
    }[event];
    return this.request('POST', path, {
      ItemId: state.itemId,
      MediaSourceId: state.itemId,
      PlaySessionId: state.playSessionId,
      PositionTicks: Math.round(state.seconds * 10000000),
      IsPaused: state.paused,
      CanSeek: true,
      PlayMethod: 'DirectStream',
      EventName: state.eventName,
      QueueableMediaTypes: ['Audio'],
    }).catch(function () {});
  };

  return {
    Server: Server,
    contentTypeOf: contentTypeOf,
  };
})();

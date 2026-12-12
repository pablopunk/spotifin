export default function handler(request, response) {
  const body = typeof request.body === 'string' ? request.body : JSON.stringify(request.body);
  console.log('receiver', String(body).slice(0, 4000));
  response.status(204).end();
}

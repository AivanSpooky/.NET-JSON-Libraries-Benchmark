import http from 'k6/http';
import { sleep } from 'k6';

export const options = {
  stages: [
    { duration: '30s', target: 10 },
    { duration: '1m', target: 500 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'],
  },
};

const appPort = __ENV.APP_PORT || '8081';

export default function () {
  http.get(`http://host.docker.internal:${appPort}/api/json/deserialize/nested`);
  sleep(1);
}
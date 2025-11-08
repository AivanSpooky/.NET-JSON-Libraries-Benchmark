import http from 'k6/http';
import { sleep } from 'k6';

export const options = {
  stages: [
    { duration: '30s', target: 10 },  // Ramp-up to normal load
    { duration: '1m', target: 50 },   // High load for degradation/max
    { duration: '30s', target: 0 },   // Ramp-down for recovery
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'],  // 95% of requests under 500ms
  },
};

const appPort = __ENV.APP_PORT || '8081';

export default function () {
  http.get(`http://host.docker.internal:${appPort}/api/json/serialize/nested`);
  http.get(`http://host.docker.internal:${appPort}/api/json/deserialize/nested`);
  sleep(1);
}
import http from 'k6/http';

export const options = {
  discardResponseBodies: true,
  scenarios: {
    recovery_scenario: {
      executor: 'constant-arrival-rate',
      rate: parseInt(__ENV.RECOVERY_RPS) || 10,
      timeUnit: '1s',
      duration: '2m',
      preAllocatedVUs: 10,
      maxVUs: 50,
    },
  },
  thresholds: {
    http_req_duration: ['p(95)<' + (__ENV.STABLE_MS || 500)],
  },
};

const appPort = __ENV.APP_PORT || '8081';

export default function () {
  http.get(`http://host.docker.internal:${appPort}/api/json/deserialize/nested`);
}
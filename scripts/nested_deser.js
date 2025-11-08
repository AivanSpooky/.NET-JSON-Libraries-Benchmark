import http from 'k6/http';

export const options = {
  discardResponseBodies: true,
  scenarios: {
    recovery_scenario: {
      executor: 'constant-vus',
      vus: parseInt(__ENV.PEAK_VUS) || 500,
      duration: __ENV.PEAK_DURATION || '2m',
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
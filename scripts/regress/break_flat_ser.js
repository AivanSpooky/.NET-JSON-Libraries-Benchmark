import http from 'k6/http';
import { check, fail } from 'k6';

export const options = {
  discardResponseBodies: true,
  scenarios: {
    break_scenario: {
      executor: 'ramping-arrival-rate',
      startRate: 1000,  // Initiate at elevated rate to expedite break point detection
      timeUnit: '1s',
      preAllocatedVUs: 100,
      maxVUs: 5000,
      stages: [
        { duration: '10m', target: 5000 },  // Accelerated ramp-up phase
      ],
    },
  },
  thresholds: {
    http_req_failed: [{ threshold: 'rate<0.05', abortOnFail: true }],
    http_req_duration: [{ threshold: 'p(95)<1000', abortOnFail: true }],
  },
};

const appPort = __ENV.APP_PORT || '8081';
const timeoutSeconds = parseInt(__ENV.TIMEOUT_SECONDS) || 15;

export default function () {
  const res = http.get(`http://host.docker.internal:${appPort}/api/json/serialize/flat`, { timeout: `${timeoutSeconds * 1000}` });
  check(res, {
    'response within timeout': (r) => r.timings.duration < timeoutSeconds * 1000,
  }) || fail('Server response exceeded timeout threshold; break point identified');
}
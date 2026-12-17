import http from 'k6/http';
import { check, sleep } from 'k6';
export const options = {
  stages: [5,10,15,20,20,0].map(target=>({duration:'30s',target})),
  thresholds: {
    http_req_duration:['p(95)<300'],
    http_req_failed:['rate<0.01'],
    checks:['rate>0.99'],
    http_reqs:['count>250']
  }
};
export default function(){
  const endpoint = Math.random()<0.75 ? '/cases' : '/events';
  const r = http.get('http://127.0.0.1:8888'+endpoint,{
    headers:{Host:'desk.test'},timeout:'2s'
  });
  check(r,{
    'HTTP 200': x=>x.status===200,
    'JSON list': x=>{try{return Array.isArray(x.json());}catch(e){return false;}}
  });
  sleep(0.1);
}

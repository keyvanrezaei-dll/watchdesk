import http from 'k6/http';
import {check,sleep} from 'k6';
export const options={
  stages:__ENV.WATCH_HPA==="1" ? [{duration:"20s",target:10},{duration:"90s",target:10},{duration:"10s",target:0}] : [{duration:'5s',target:5},{duration:'15s',target:10},{duration:'5s',target:0}],
  thresholds:{http_req_failed:['rate<0.01'],http_req_duration:['p(95)<300'],checks:['rate==1'],http_reqs:['count>250']}
};
export default function(){
  const r=http.get('http://127.0.0.1:'+__ENV.DESK_PORT+'/'+(__ITER%4?'cases':'events'),{timeout:'2s'});
  check(r,{'valid list':x=>x.status===200 && Array.isArray(x.json())});
  sleep(__ENV.WATCH_HPA==="1" ? 0.05 : 0.2);
}

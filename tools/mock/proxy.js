// Servidor de PRUEBA: hace de api.anthropic.com con datos inventados y no deja salir nada a internet.
// Se usa solo en las pruebas automáticas, con una sesión falsa. El widget no lo incluye.
process.on("uncaughtException",()=>{});
const http=require('http'),https=require('https'),fs=require('fs'),net=require('net');
const now=Date.now(),iso=h=>new Date(now+h*3600e3).toISOString(),m=process.env.MODE||'ok';
const usage={five_hour:{utilization:37,resets_at:iso(2.4)},seven_day:{utilization:61,resets_at:iso(80)},seven_day_opus:null,seven_day_sonnet:null,
limits:[{kind:'session',group:'session',percent:37,resets_at:iso(2.4),scope:null,severity:'normal',is_active:true},{kind:'weekly_all',group:'weekly',percent:61,resets_at:iso(80),scope:null,severity:'normal',is_active:false},{kind:'weekly_scoped',group:'weekly',percent:84,resets_at:iso(80),scope:{model:{display_name:'Fable'},surface:null},severity:'warning',is_active:false}],
extra_usage:{is_enabled:false,monthly_limit:null,used_credits:null,utilization:null,currency:'USD'}};
const s=https.createServer({key:fs.readFileSync('s.key'),cert:fs.readFileSync('s.crt')},(q,r)=>{q.resume();q.on('end',()=>{console.log(q.method,q.headers.host,q.url);
 r.setHeader('content-type','application/json');
 if(q.url.startsWith('/api/oauth/usage')){ if(m==='429'){r.statusCode=429;r.setHeader('retry-after','600');return r.end('{"type":"error","error":{"type":"rate_limit_error","message":"slow"}}')} if(m==='401'){r.statusCode=401;return r.end('{"type":"error","error":{"type":"authentication_error","message":"OAuth token has expired"}}')} if(m==='500'){r.statusCode=500;return r.end('{}')} return r.end(JSON.stringify(usage));}
 if(q.url.includes('/oauth/token')){r.statusCode=400;return r.end('{"error":"invalid_grant"}')}
 r.statusCode=404; r.end('{}')})}).listen(0,'127.0.0.1',()=>{
 const p=http.createServer((q,r)=>{r.statusCode=502;r.end()});
 p.on('connect',(q,c)=>{ if(m==='offline'){c.end('HTTP/1.1 502 Bad Gateway\r\n\r\n');return}
  const u=net.connect(s.address().port,'127.0.0.1',()=>{c.write('HTTP/1.1 200 OK\r\n\r\n');u.pipe(c);c.pipe(u)});u.on('error',()=>c.destroy());c.on('error',()=>u.destroy())});
 p.listen(+process.env.PORT,'127.0.0.1')});

// 화면 파일만 저장해 두고, 인터넷이 느리거나 끊기면 저장본으로 연다. 데이터(Supabase)는 저장하지 않음
const C='f3-shell-1';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith('f3-shell-')&&k!==C).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{
  const u=new URL(e.request.url);
  if(e.request.method!=='GET'||u.origin!==location.origin||e.request.mode!=='navigate')return;
  const key=new URL('./',self.registration.scope).href;
  const net=fetch(e.request).then(r=>{if(r.ok&&u.href.split(/[?#]/)[0]===key){const c=r.clone();e.waitUntil(caches.open(C).then(x=>x.put(key,c)));}return r;});
  e.respondWith((async()=>{const old=await caches.match(key);if(!old)return net;
    const slow=new Promise(r=>setTimeout(()=>r(old),4000));
    return Promise.race([net.catch(()=>old),slow]);})());
  e.waitUntil(net.catch(()=>{}));
});
self.addEventListener('notificationclick',e=>{e.notification.close();e.waitUntil(self.clients.matchAll({type:'window'}).then(cs=>cs.length?cs[0].focus():self.clients.openWindow('./')));});

const cacheName='gensokyo-summer-v20.1';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 await Promise.all((await caches.keys()).filter(name=>name.startsWith('gensokyo-summer-')&&name!==cacheName).map(name=>caches.delete(name)));
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 if(event.request.method!=='GET'||new URL(event.request.url).origin!==location.origin)return;
 event.respondWith((async()=>{
  const c=await caches.open(cacheName);
  if(event.request.mode==='navigate'){
   try{return await fetch(event.request)}catch{const saved=await c.match(new URL('index.html',self.registration.scope).href);if(saved)return saved;throw Error('offline')}
  }
  return (await c.match(event.request,{ignoreSearch:true}))||fetch(event.request);
 })());
});

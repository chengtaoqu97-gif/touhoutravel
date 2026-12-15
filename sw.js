const cacheName='gensokyo-summer-v23.0';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 const keys=await caches.keys();
 await Promise.all(keys.filter(k=>k.startsWith('gensokyo-summer-v')&&k!==cacheName).map(k=>caches.delete(k)));
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 const req=event.request, url=new URL(req.url);
 if(req.method!=='GET'||url.origin!==location.origin||req.cache==='no-store'||url.searchParams.has('repair'))return;
 event.respondWith((async()=>{
  let cache;
  try {cache=await caches.open(cacheName)} catch {return fetch(req)}
  if(req.mode==='navigate'){
   try{return await fetch(req)}catch{
    const saved=await cache.match(new URL('index.html',self.registration.scope).href);
    if(saved)return saved;
    throw Error('offline');
   }
  }
  return (await cache.match(req,{ignoreSearch:true}).catch(()=>null))||fetch(req);
 })());
});

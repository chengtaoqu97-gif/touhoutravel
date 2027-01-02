const cacheNames=['gensokyo-summer-v57.0','gensokyo-summer-v56.1','gensokyo-summer-v56.0','gensokyo-summer-v55.1','gensokyo-summer-v55.0','gensokyo-summer-v54.0','gensokyo-summer-v53.0','gensokyo-summer-v52.0','gensokyo-summer-v51.0','gensokyo-summer-v50.0','gensokyo-summer-v49.0','gensokyo-summer-v45.0','gensokyo-summer-v44.0','gensokyo-summer-v43.0','gensokyo-summer-v42.1','gensokyo-summer-v42.0','gensokyo-summer-v41.0','gensokyo-summer-v40.0','gensokyo-summer-v39.0','gensokyo-summer-v38.0','gensokyo-summer-v37.0','gensokyo-summer-v36.0','gensokyo-summer-v35.0','gensokyo-summer-v34.0','gensokyo-summer-v33.0','gensokyo-summer-v32.0','gensokyo-summer-v31.0','gensokyo-summer-v30.0','gensokyo-summer-v29.0','gensokyo-summer-v28.0','gensokyo-summer-v27.0','gensokyo-summer-v26.1','gensokyo-summer-v26.0','gensokyo-summer-v25.0','gensokyo-summer-v23.0','gensokyo-summer-v22.6'];
self.addEventListener('install',()=>self.skipWaiting());
// Preserve older caches for open tabs and offline players.
self.addEventListener('activate',event=>event.waitUntil(self.clients.claim()));
async function lookup(request){
 for(const cacheName of cacheNames){
  const saved=await caches.match(request,{cacheName,ignoreSearch:true}).catch(()=>null);
  if(saved)return saved;
 }
}
self.addEventListener('fetch',event=>{
 const req=event.request, url=new URL(req.url);
 if(req.method!=='GET'||url.origin!==location.origin||req.cache==='no-store'||url.searchParams.has('repair')||!url.href.startsWith(self.registration.scope))return;
 event.respondWith((async()=>{
  if(req.mode==='navigate'){
   try{return await fetch(req)}catch{
    const saved=await lookup(new URL('index.html',self.registration.scope).href);
    if(saved)return saved;
    throw Error('offline');
   }
  }
  return (await lookup(req))||fetch(req);
 })());
});

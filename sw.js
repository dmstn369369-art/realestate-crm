// 폰 갤러리의 "공유"에서 브로키드를 고르면 사진을 받아 이 기기에 잠시 넣어 두고 사진함 화면을 연다.
// 그 밖의 요청은 건드리지 않는다. 화면이나 자료를 저장(캐시)하지 않으므로 사이트 반영에 영향이 없다.
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));

// index.html의 _pbDb와 같은 이름·버전이어야 한다
function openDb(){
  return new Promise((ok,no)=>{
    const r=indexedDB.open('brokid_photo_send',1);
    r.onupgradeneeded=()=>r.result.createObjectStore('photos',{keyPath:'id'});
    r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error);
  });
}
async function receive(request){
  let got=0;
  try{
    const files=(await request.formData()).getAll('photos').filter(f=>f&&f.size);
    const db=await openDb();
    await new Promise((ok,no)=>{
      const tx=db.transaction('photos','readwrite'),at=Date.now();
      files.forEach((file,i)=>tx.objectStore('photos').put({id:crypto.randomUUID(),file,name:file.name||'',modified:file.lastModified||0,seq:at+i/1000}));
      tx.oncomplete=ok;tx.onerror=tx.onabort=()=>no(tx.error);
    });
    db.close();
    got=files.length;
  }catch(err){console.error('[사진 받기]',err);}
  return Response.redirect('/?box='+(got||'fail'),303);
}
self.addEventListener('fetch',e=>{
  if(e.request.method==='POST'&&new URL(e.request.url).pathname==='/share-photos')e.respondWith(receive(e.request));
});

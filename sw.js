/* Rattana POS 6.18.79 — cache public application files only.
   Never cache Supabase/API traffic, authentication, customer data or POSTs. */
'use strict';
const VERSION='6.18.79';
const ROOT=new URL('./',self.registration.scope);
const CACHE='rattana-offline-app-'+VERSION+'-'+ROOT.pathname;
const OCR_CACHE='rattana-offline-ocr-v1-'+ROOT.pathname;
const SHELL=new URL('index.html',ROOT).href;
const STATIC=['index.html','manifest.webmanifest','icon-192.png','icon-512.png'].map(x=>new URL(x,ROOT).href);
const LIBS=[
 'https://cdn.tailwindcss.com/',
 'https://cdn.jsdelivr.net/npm/chart.js',
 'https://unpkg.com/html5-qrcode@2.3.8/html5-qrcode.min.js',
 'https://cdn.jsdelivr.net/npm/qrcodejs@1.0.0/qrcode.min.js',
 'https://cdn.jsdelivr.net/npm/jsbarcode@3.11.6/dist/JsBarcode.all.min.js',
 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2'
].map(x=>new URL(x).href);
const REQUIRED=[...STATIC,...LIBS];
let preparePromise=null;
function publicOcrURL(u){
  if(u.origin==='https://cdn.jsdelivr.net'&&/^\/npm\/tesseract\.js(?:-core)?@[^/]+\//.test(u.pathname))return true;
  if(u.origin==='https://tessdata.projectnaptha.com'&&/\/(tha|eng)\.traineddata(?:\.gz)?$/.test(u.pathname))return true;
  if(u.origin==='https://cdn.jsdelivr.net'&&/^\/npm\/@tesseract\.js-data\/(tha|eng)@/.test(u.pathname))return true;
  return false;
}
async function fetchWithTimeout(input,init={},ms=16000){
  const controller=new AbortController(),t=setTimeout(()=>controller.abort(),ms);
  try{return await fetch(input,{...init,signal:controller.signal})}finally{clearTimeout(t)}
}
function acceptable(res){return res&&(res.ok||res.type==='opaque')}
async function warmStatic(cache,url){
  if(await cache.match(url,{ignoreVary:true}))return;
  const response=await fetchWithTimeout(url,{cache:'reload',credentials:'same-origin',mode:'same-origin'});
  if(!response.ok)throw new Error('HTTP '+response.status);
  if(url===SHELL){const html=await response.clone().text();if(!html.includes('name="rattana-pos-version" content="'+VERSION+'"'))throw new Error('App version mismatch')}
  await cache.put(url,response);
}
async function warmLib(cache,url){
  if(await cache.match(url,{ignoreVary:true}))return;
  let res;
  try{res=await fetchWithTimeout(url,{mode:'cors',credentials:'omit',cache:'reload'});if(!res.ok)throw new Error('HTTP '+res.status)}
  catch(e){res=await fetchWithTimeout(url,{mode:'no-cors',credentials:'omit',cache:'reload'});if(!acceptable(res))throw e}
  await cache.put(url,res);
}
async function status(){
  const c=await caches.open(CACHE),missing=[];
  for(const url of REQUIRED)if(!await c.match(url,{ignoreVary:true}))missing.push(url);
  return {version:VERSION,ready:missing.length===0,missing};
}
async function prepare(){
  if(preparePromise)return preparePromise;
  preparePromise=(async()=>{
    const cache=await caches.open(CACHE);
    // The version-checked HTML is mandatory; public dependencies can be retried without deleting it.
    await warmStatic(cache,SHELL);
    await Promise.allSettled([...STATIC.filter(x=>x!==SHELL).map(x=>warmStatic(cache,x)),...LIBS.map(x=>warmLib(cache,x))]);
    return status();
  })().finally(()=>{preparePromise=null});
  return preparePromise;
}
self.addEventListener('install',event=>{event.waitUntil((async()=>{await prepare();await self.skipWaiting()})())});
self.addEventListener('activate',event=>{event.waitUntil((async()=>{
  // Delete only previous caches created by THIS app and scope. No localStorage/IndexedDB/cache-wide clearing.
  for(const name of await caches.keys())if(name.startsWith('rattana-offline-app-')&&name.endsWith('-'+ROOT.pathname)&&name!==CACHE)await caches.delete(name);
  await self.clients.claim();
})())});
async function serveShell(){
  const cache=await caches.open(CACHE),saved=await cache.match(SHELL,{ignoreVary:true});
  if(saved)return saved;
  // If storage was evicted, try to restore this version. No cached user-specific URL.
  try{await warmStatic(cache,SHELL);const restored=await cache.match(SHELL,{ignoreVary:true});if(restored)return restored}
  catch(e){}
  return new Response('<!doctype html><html lang="th"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Rattana POS</title><body style="font:18px Tahoma,sans-serif;padding:32px"><h1>ยังไม่พร้อมออฟไลน์</h1><p>เชื่อมอินเทอร์เน็ต เปิดโปรแกรมอีกครั้ง แล้วรอเตรียมไฟล์ให้ครบ ข้อมูลร้านที่เก็บในเครื่องไม่ได้ถูกลบ</p><button onclick="location.reload()">ลองอีกครั้ง</button></body></html>',{status:503,headers:{'Content-Type':'text/html; charset=utf-8'}});
}
async function servePublic(request,cacheName){
  const cache=await caches.open(cacheName),saved=await cache.match(request.url,{ignoreVary:true});
  if(saved&&(saved.type!=='opaque'||request.mode==='no-cors'))return saved;
  try{
    const response=await fetch(request);
    if(acceptable(response)){try{await cache.put(request.url,response.clone())}catch(e){/* storage full; don't break live page */}}
    return response;
  }catch(e){return Response.error()}
}
self.addEventListener('fetch',event=>{
  const req=event.request;if(req.method!=='GET')return;
  const u=new URL(req.url);
  if(u.origin===ROOT.origin&&req.mode==='navigate'&&(u.pathname===ROOT.pathname||u.pathname===new URL(SHELL).pathname)){event.respondWith(serveShell());return}
  if(STATIC.includes(u.href)||LIBS.includes(u.href)){event.respondWith(servePublic(req,CACHE));return}
  if(publicOcrURL(u)){event.respondWith(servePublic(req,OCR_CACHE));return}
  // Every other request, particularly *.supabase.co, goes directly to the network.
});
self.addEventListener('message',event=>{
  if(!event.ports?.[0])return;
  const type=event.data?.type;if(type!=='PREPARE_OFFLINE'&&type!=='OFFLINE_STATUS')return;
  event.waitUntil((async()=>{let result;try{result=type==='PREPARE_OFFLINE'?await prepare():await status()}catch(e){result={version:VERSION,ready:false,missing:[String(e?.message||e)]}}event.ports[0].postMessage(result)})());
});

// 停用離線快取：舊版手機抓到這支後自己解除，不攔任何請求
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(clients.claim().then(()=>self.registration.unregister())));

// Yalnızca bildirim için: sayfayı saklamaz, istekleri izlemez
addEventListener("install", () => skipWaiting());
addEventListener("push", e => e.waitUntil(registration.showNotification("Masada biri var", {
  body: "Biri şu an karşısına oturacak birini bekliyor. Hemen gelirsen denk gelebilirsiniz.",
  icon: "/simge/192.png", lang: "tr", tag: "masa" })));
addEventListener("notificationclick", e => {
  e.notification.close();
  e.waitUntil(clients.matchAll({ type: "window", includeUncontrolled: true }).then(l => l[0] ? l[0].focus() : clients.openWindow("/")));
});

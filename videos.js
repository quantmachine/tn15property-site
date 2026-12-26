// Play a video in the grid. Without JavaScript, the links open YouTube.
document.querySelectorAll('a.video').forEach(function (a) {
  a.addEventListener('click', function (e) {
    if (e.ctrlKey || e.metaKey || e.shiftKey) return;
    var thumb = a.querySelector('.thumb');
    e.preventDefault();
    if (thumb.querySelector('iframe')) return;
    var f = document.createElement('iframe');
    f.src = 'https://www.youtube-nocookie.com/embed/' + a.dataset.id + '?autoplay=1&rel=0';
    f.title = a.querySelector('.title').textContent;
    f.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen';
    f.referrerPolicy = 'strict-origin-when-cross-origin';
    f.allowFullscreen = true;
    thumb.replaceChildren(f);
    f.focus();
  });
});

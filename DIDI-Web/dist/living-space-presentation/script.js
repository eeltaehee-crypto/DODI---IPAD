(() => {
  const slides = [...document.querySelectorAll('.slide')];
  const stage = document.getElementById('stage');
  let page = 0;
  let locked = false;

  document.querySelectorAll('.ink-path').forEach((path) => {
    const length = Math.ceil(path.getTotalLength());
    path.style.strokeDasharray = String(length);
    path.style.strokeDashoffset = String(length);
  });

  const currentVideo = () => slides[page]?.querySelector('video') || null;
  const pageFiveVideo = document.getElementById('pageFiveVideo');
  function fitPageFiveVideo() {
    if (!pageFiveVideo) return;
    const stageBox = stage.getBoundingClientRect();
    const ratio = pageFiveVideo.videoWidth && pageFiveVideo.videoHeight
      ? pageFiveVideo.videoWidth / pageFiveVideo.videoHeight
      : 720 / 1564;
    let height = stageBox.height * .96;
    let width = height * ratio;
    const maxWidth = stageBox.width * .8;
    if (width > maxWidth) {
      width = maxWidth;
      height = width / ratio;
    }
    pageFiveVideo.style.setProperty('width', `${width}px`, 'important');
    pageFiveVideo.style.setProperty('height', `${height}px`, 'important');
    pageFiveVideo.style.setProperty('max-width', 'none', 'important');
    pageFiveVideo.style.setProperty('max-height', 'none', 'important');
    pageFiveVideo.style.setProperty('object-fit', 'contain', 'important');
    pageFiveVideo.style.setProperty('object-position', 'center', 'important');
  }
  pageFiveVideo?.addEventListener('loadedmetadata', fitPageFiveVideo);
  pageFiveVideo?.addEventListener('loadeddata', fitPageFiveVideo);
  window.addEventListener('resize', fitPageFiveVideo);
  const startVideo = () => {
    const video = currentVideo();
    if (!video || !video.paused) return;
    if (video.ended) video.currentTime = 0;
    const slide = slides[page];
    slide.classList.add('playing');
    video.controls = true;
    const attempt = video.play();
    if (attempt && typeof attempt.catch === 'function') attempt.catch(() => {
      slide.classList.remove('playing');
      video.controls = false;
    });
  };

  function restartPage(index) {
    const slide = slides[index];
    slide.classList.remove('active','leaving');
    void slide.offsetWidth;
    slide.classList.add('active');
    if (index === 0) {
      slide.querySelectorAll('.mascot').forEach((el) => {
        el.style.animation = 'none';
        void el.offsetWidth;
        el.style.animation = '';
      });
    }
    const video = slide.querySelector('video');
    if (video) {
      video.pause();
      try { video.currentTime = 0; } catch (_) {}
      video.controls = false;
      slide.classList.remove('playing');
      if (video === pageFiveVideo) fitPageFiveVideo();
    }
  }

  function go(next) {
    if (locked || next < 0 || next >= slides.length || next === page) return;
    locked = true;
    const old = slides[page];
    old.querySelector('video')?.pause();
    old.classList.remove('active');
    old.classList.add('leaving');
    page = next;
    restartPage(page);
    window.setTimeout(() => { old.classList.remove('leaving'); locked = false; }, 700);
  }

  document.getElementById('prev').addEventListener('click', () => go(page - 1));
  document.getElementById('next').addEventListener('click', () => {
    if (currentVideo()?.paused) return startVideo();
    go(page + 1);
  });
  document.querySelectorAll('.play-cue').forEach((button) => button.addEventListener('click', startVideo));
  document.querySelectorAll('.video-slide video').forEach((video) => {
    video.addEventListener('click', () => {
      if (!video.controls && video.paused) startVideo();
    });
    video.addEventListener('ended', () => video.closest('.video-slide')?.classList.remove('playing'));
    video.addEventListener('error', () => video.closest('.video-slide')?.querySelector('.play-cue')?.setAttribute('aria-label','영상을 재생할 수 없습니다'));
  });

  document.getElementById('fullscreen').addEventListener('click', async () => {
    try {
      if (!document.fullscreenElement) await document.getElementById('theater').requestFullscreen();
      else await document.exitFullscreen();
    } catch (_) {}
  });

  stage.addEventListener('click', (event) => {
    if (event.target.closest('button,video,a')) return;
    const rect = stage.getBoundingClientRect();
    const localX = event.clientX - rect.left;
    const edge = rect.width * .12;
    if (localX < edge) go(page - 1);
    else if (localX > rect.width - edge) {
      if (currentVideo()?.paused) startVideo(); else go(page + 1);
    } else if (currentVideo()?.paused) startVideo();
  });

  window.addEventListener('keydown', (event) => {
    if (event.altKey || event.ctrlKey || event.metaKey) return;
    if (event.code === 'ArrowRight' || event.code === 'ArrowDown') { event.preventDefault(); go(page + 1); }
    else if (event.code === 'ArrowLeft' || event.code === 'ArrowUp') { event.preventDefault(); go(page - 1); }
    else if (event.code === 'Space') {
      event.preventDefault();
      const video = currentVideo();
      if (video) {
        if (video.paused) startVideo();
        else video.pause();
      } else go(page + 1);
    } else if (event.key.toLowerCase() === 'f') {
      document.getElementById('fullscreen').click();
    } else if (event.key === 'Escape' && document.fullscreenElement) document.exitFullscreen();
  });

  restartPage(0);
})();


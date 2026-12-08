// The homepage's "One post, start to finish" rail fills in as the reader scrolls: a step is reached while
// its top is above the line 65% of the way down the window, so scrolling back up empties it again.
// Measured on scroll and resize, not with IntersectionObserver, which says nothing when a jump (an anchor,
// Page Down, the scrollbar) carries a step from below the line to above the window in one go.
// Without JS (or before this runs) every step shows as reached, the finished state, because the waiting
// look is scoped to html.journey-live.
(function () {
  const steps = [...document.querySelectorAll('.journey-step')];
  if (!steps.length) return;

  let queued = false;
  function update() {
    queued = false;
    const line = window.innerHeight * 0.65;
    steps.forEach(function (step) {
      step.classList.toggle('is-reached', step.getBoundingClientRect().top < line);
    });
  }
  function queue() {
    if (!queued) { queued = true; requestAnimationFrame(update); }
  }

  update();
  document.documentElement.classList.add('journey-live');
  window.addEventListener('scroll', queue, { passive: true });
  window.addEventListener('resize', queue);
})();

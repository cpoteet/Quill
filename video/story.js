// The showcase story: everything the intro video, the site's stills, the seeded Studio site and the
// live demo show. Bodies are WordPress block markup; images refer to Story.media by key through
// {{media:<key>:id}} and {{media:<key>:src}}, which Story.resolve fills in (the stage with its own
// photos, the seed script with uploaded attachments). Design: docs/superpowers/specs/2026-12-06-showcase-stage-design.md
//
// A classic script: other stage scripts read `Story` by bare identifier (a top-level const is not on
// window); Node requires it.

const Story = (() => {
  const B = {
    p: text => `<!-- wp:paragraph -->
<p>${text}</p>
<!-- /wp:paragraph -->`,
    h2: text => `<!-- wp:heading -->
<h2 class="wp-block-heading">${text}</h2>
<!-- /wp:heading -->`,
    h3: text => `<!-- wp:heading {"level":3} -->
<h3 class="wp-block-heading">${text}</h3>
<!-- /wp:heading -->`,
    list: (items, ordered) => {
      const tag = ordered ? 'ol' : 'ul'
      return `<!-- wp:list${ordered ? ' {"ordered":true}' : ''} -->
<${tag} class="wp-block-list">${items.map(i => `<!-- wp:list-item -->
<li>${i}</li>
<!-- /wp:list-item -->`).join('\n')}</${tag}>
<!-- /wp:list -->`
    },
    img: (key, alt, caption) => `<!-- wp:image {"id":{{media:${key}:id}},"sizeSlug":"large","linkDestination":"none"} -->
<figure class="wp-block-image size-large"><img src="{{media:${key}:src}}" alt="${alt}" class="wp-image-{{media:${key}:id}}"/>${caption ? `<figcaption class="wp-element-caption">${caption}</figcaption>` : ''}</figure>
<!-- /wp:image -->`,
    quote: (text, cite) => `<!-- wp:quote -->
<blockquote class="wp-block-quote">${B.p(text)}${cite ? `<cite>${cite}</cite>` : ''}</blockquote>
<!-- /wp:quote -->`,
  }
  const doc = (...blocks) => blocks.join('\n\n')
  const FOOTNOTES = '<!-- wp:footnotes /-->'

  // Each has a photo, video/photos/<key>.webp (Photos.library, in this order).
  const media = [
    ['upper-basin', 'Upper basin at first light', 'Snow-streaked peaks above a still lake at first light', 'First light on the upper basin, from the saddle above our second camp.'],
    ['creek-forest', 'Creek forest', 'Pine forest along the creek on the first morning', 'The creek trail, an hour in.'],
    ['lower-lake-dusk', 'Lower lake at dusk', 'Dusk over the lower lake from camp', 'Dusk at the lower lake, night one.'],
    ['spruce-cloud', 'Spruce in cloud', 'Low cloud over a damp spruce forest', 'Cloud sitting on the spruce all afternoon.'],
    ['frozen-tarn', 'Frozen tarn', 'Snowfields and a frozen tarn below the pass', 'The tarn below the pass, still frozen in July.'],
    ['red-ridge', 'Red ridge', 'A rust-coloured ridge under a warm evening sky', 'The east ridge in the last of the sun.'],
    ['night-ridge', 'Ridge at night', 'A dark ridgeline under a small moon', 'Moonrise over the ridge, too cold to stay up for.'],
    ['high-meadow', 'High meadow', 'A green meadow with scattered pines below the pass', 'The meadow below the pass, on the way down.'],
    ['sunset-lake', 'Sunset lake', 'A low sun reflected in a calm lake', 'Sunset from the second beach.'],
    ['snow-ridge', 'Snow ridge', 'Grey peaks with snow on the upper slopes', 'Snow on the high ridge in June.'],
    ['lakeshore', 'Lakeshore', 'A forested lakeshore under a pale sky', 'The lakeshore loop from the north lot.'],
    ['grey-hills', 'Grey hills', 'Layered grey hills in soft light', 'The hills east of town on a flat grey day.'],
  ].map(([key, title, alt, caption], photo) => ({ key, photo, title, alt, caption }))
  const m = key => media.find(x => x.key === key)
  const img = (key, withCaption = true) => B.img(key, m(key).alt, withCaption ? m(key).caption : '')

  const FN = 'fn-7c1e2a90-4b3d-4f6e-9a21-5d8c0b7e3f14'
  const tabPanel = (label, body) => `<!-- wp:tab-panel {"label":"${label}"} -->
<section role="tabpanel" tabindex="0" class="wp-block-tab-panel">${body}</section>
<!-- /wp:tab-panel -->`
  const column = (title, items) => `<!-- wp:column -->
<div class="wp-block-column">${B.h3(title)}
${B.list(items)}</div>
<!-- /wp:column -->`

  const opening = doc(
    img('upper-basin'),
    B.p('We left the trailhead well before sunrise, when the meadow was still grey and quiet and the lake below camp was still holding on to the last few stars, because the loop is thirty-one miles long and we wanted the long climb behind us before the afternoon storms.'),
    `<!-- wp:pullquote -->
<figure class="wp-block-pullquote"><blockquote><p>Above the tree line, the trail stops being a path and becomes a guess you make together.</p></blockquote></figure>
<!-- /wp:pullquote -->`,
    B.h2('Three days on the loop'),
    `<!-- wp:tabs -->
<div class="wp-block-tabs"><!-- wp:tab-list -->
<div role="tablist" class="wp-block-tab-list"><button type="button" role="tab">Day 1</button><button type="button" role="tab">Day 2</button><button type="button" role="tab">Day 3</button></div>
<!-- /wp:tab-list -->

<!-- wp:tab-panels -->
<div class="wp-block-tab-panels">${[
      tabPanel('Day 1', B.p('An easy nine miles through old forest, following the creek most of the way. We camped early at the lower lake and watched the ridge we would cross tomorrow turn orange, then pink, then nothing at all.')),
      tabPanel('Day 2', B.p('The hard one. Switchbacks from first light, a boulder field that took an hour longer than the map suggested, and then the pass: wind, snow in the gullies, and the whole basin laid out below us.') + '\n' + B.p('We ate lunch behind a rock and did not talk much.')),
      tabPanel('Day 3', B.p('Downhill nearly all the way, which sounds kinder than it is. Knees complained, the creek crossings were higher than on the first day, and the first cold drink at the car was the best thing either of us had tasted all week.')),
    ].join('\n\n')}</div>
<!-- /wp:tab-panels --></div>
<!-- /wp:tabs -->`,
    B.h2('What we carried'),
    `<!-- wp:columns -->
<div class="wp-block-columns">${column('Packed', ['A warm puffy and a rain shell', 'Two litres of water each, and a filter', 'Paper map and compass', 'Microspikes for the snow on the pass'])}

${column('Left at home', ['The second stove', 'A camp chair, after a long argument', 'The novel I never open on trips', 'Anything cotton'])}</div>
<!-- /wp:columns -->`,
    B.h2('By the numbers'),
    B.p(`Most of the climbing came on the second day, in the four miles below the pass.<sup data-fn="${FN}" class="fn"><a href="#${FN}" id="${FN}-link">1</a></sup>`),
    `<!-- wp:table -->
<figure class="wp-block-table"><table><thead><tr><th>Day</th><th>Miles</th><th>Elevation gain</th></tr></thead><tbody><tr><td>1</td><td>9.2</td><td>1,850 ft</td></tr><tr><td>2</td><td>11.6</td><td>4,120 ft</td></tr><tr><td>3</td><td>10.4</td><td>1,460 ft</td></tr></tbody></table><figcaption class="wp-element-caption">From the watch, rounded.</figcaption></figure>
<!-- /wp:table -->`,
    B.h2('The basin in pictures'),
    `<!-- wp:gallery {"ids":[{{media:creek-forest:id}},{{media:lower-lake-dusk:id}},{{media:frozen-tarn:id}}],"columns":3,"linkTo":"none"} -->
<figure class="wp-block-gallery has-nested-images columns-3 is-cropped">${[img('creek-forest', false), img('lower-lake-dusk', false), img('frozen-tarn', false)].join('\n')}</figure>
<!-- /wp:gallery -->`,
    FOOTNOTES,
  )
  const footnotes = JSON.stringify([{ id: FN, content: 'Measured on a watch, so take the last digit with a pinch of salt. The park’s own sign says thirty.' }])

  // What the video's write beat types, in order.
  const closing = {
    heading: 'Next time',
    paragraph: 'We will do it again in September, when the snow on the pass is gone and the mosquitoes have given up.',
    accordionHeading: 'What I’d pack next time',
    accordionPanel: 'Lighter boots, a second pair of socks for the creek crossings, and more water than seems sensible.',
  }
  closing.html = doc(
    B.h2(closing.heading),
    B.p(closing.paragraph),
    `<!-- wp:accordion -->
<div role="group" class="wp-block-accordion"><!-- wp:accordion-item -->
<div class="wp-block-accordion-item"><!-- wp:accordion-heading -->
<h3 class="wp-block-accordion-heading has-icon has-icon-right"><button type="button" class="wp-block-accordion-heading__toggle"><span class="wp-block-accordion-heading__toggle-title">${closing.accordionHeading}</span><span class="wp-block-accordion-heading__toggle-icon" aria-hidden="true">+</span></button></h3>
<!-- /wp:accordion-heading -->

<!-- wp:accordion-panel -->
<div role="region" class="wp-block-accordion-panel">${B.p(closing.accordionPanel)}</div>
<!-- /wp:accordion-panel --></div>
<!-- /wp:accordion-item --></div>
<!-- /wp:accordion -->`,
  )

  const item = (key, title, meta, status, type, html, extra = {}) => ({ key, title, meta, status, type, html, footnotes: '[]', ...extra })

  const post = {
    key: 'tree-line',
    title: 'Above the Tree Line',
    meta: 'Oct 9, 2026 · Draft',
    status: 'draft',
    type: 'post',
    editedAt: '2026-10-09T19:42:00',
    edited: '30 minutes ago',
    opening: { html: opening, footnotes },
    closing,
    finished: () => ({ html: opening.replace(FOOTNOTES, closing.html + '\n\n' + FOOTNOTES), footnotes }),
    // Top-level block (in the loaded opening) that the Claude beat shortens: the opening paragraph.
    shorterIndex: 1,
    // The photo the media beat drops in, after the closing section.
    dropMedia: 'high-meadow',
    // What the settings beat ticks and adds.
    categories: ['Hiking', 'Trail Notes'],
    addTags: ['alpine', 'sunrise'],
  }
  Object.defineProperty(post, 'html', { get: () => post.finished().html, enumerable: true })
  Object.defineProperty(post, 'footnotes', { value: footnotes, enumerable: true })

  const posts = [
    post,
    item('packing-light', 'Packing Light for Two Nights', 'Sep 28, 2026 · Published', 'publish', 'post', doc(
      B.p('Two nights is the sweet spot: long enough to get somewhere, short enough that every ounce still feels optional. This is the list I start from.'),
      B.h2('The big three'),
      B.list(['A one-person tent that packs smaller than a loaf of bread', 'A quilt rated ten degrees below the forecast', 'A frameless pack, because the first two make it possible']),
      B.h2('Everything else'),
      B.p('Food goes in one bag and gets weighed the night before. Anything I didn’t touch on the last trip stays home on this one, which is how the camp chair finally lost its place.'),
    )),
    item('wet-spring', 'What a Wet Spring Taught Me', 'Sep 12, 2026 · Published', 'publish', 'post', doc(
      img('spruce-cloud'),
      B.p('It rained on eleven of the fourteen days I spent outside this spring. I learned more from those eleven than from the whole of last summer.'),
      B.quote('There is no bad weather, only a bad choice of socks.', 'Overheard at the trailhead'),
      B.p('The short version: a tarp you can pitch in two minutes beats a tent you have to think about, and a dry pair of anything is worth its weight twice over.'),
    )),
    item('slow-miles', 'The Case for Slow Miles', 'Aug 30, 2026 · Published', 'publish', 'post', doc(
      B.p('Every trip report I read this year bragged about pace. Fifteen-mile days, twenty-mile days, the summit before breakfast. I want to make the case for the opposite.'),
      B.h2('What you see at two miles an hour'),
      B.p('The orchids in the ditch. The marmot that has been watching you for ten minutes. The weather turning, early enough to do something about it.'),
      B.p('Slow miles are not lazy miles. They are the ones you remember.'),
    )),
    item('lakeshore', 'Notes from the Lakeshore Loop', 'Aug 14, 2026 · Published', 'publish', 'post', doc(
      img('lakeshore'),
      B.p('An easy weekend loop with a lake on one side the whole way, which is either relaxing or maddening depending on how much you like lakes.'),
      B.list(['Start from the north lot; the south lot fills by eight', 'Camp at the second beach, not the first', 'The ranger station sells the best map of the area for two dollars'], true),
    )),
    item('paper-maps', 'Paper Maps Still Win', 'Jul 29, 2026 · Published', 'publish', 'post', doc(
      B.p('My phone has three mapping apps on it, and I still carry a folded paper map on every trip. It has never run out of battery, and it shows me the whole valley at once.'),
      B.p('A map and compass take an afternoon to learn. That afternoon is the best gear purchase I ever made.'),
    )),
  ]

  // `edited` is the phrase the masthead's Continue Writing shows, as Masthead.editedPhrase words it, and
  // `editedAt` the moment it stands for (the live demo orders Continue Writing by it, against Story.now).
  const drafts = [
    item('winter-gear', 'Winter Gear, Revisited', 'Post Draft', 'local', 'post', doc(
      B.p('Half a list, started on the train home. The plan is to go through every piece of winter gear and decide what earns its place.'),
      B.h2('Keep'),
      B.list(['The heavy mittens', 'Insulated bottle covers']),
      B.h2('Not sure yet'),
      B.p('The second pair of gaiters. The thermos that leaks a little.'),
    ), { edited: '2 hours ago', editedAt: '2026-10-09T18:12:00' }),
    item('workshop-dates', 'Workshop Dates', 'Page Draft', 'local', 'page', doc(
      B.p('Map-and-compass afternoons for 2027. Dates go here once the library confirms the room.'),
      B.list(['March: the basics, indoors', 'April: a short walk on the lakeshore trail', 'May: a full day off-trail'], true),
    ), { edited: 'yesterday', editedAt: '2026-10-08T17:00:00' }),
    item('ridge-dusk', 'Ridge Walk at Dusk', 'Post Draft', 'local', 'post', doc(
      B.p('Notes for a short piece about the evening walk along the east ridge: the light, the wind dropping, the town coming on below.'),
    ), { edited: 'Sep 30', editedAt: '2026-09-30T19:00:00' }),
  ]

  const pages = [
    item('about', 'About', 'Jan 4, 2026 · Published', 'publish', 'page', doc(
      B.p('I write about walking slowly through high places, mostly on weekends, mostly with a paper map. This site has been going since 2019.'),
    )),
    item('gear-list', 'Gear List', 'Oct 7, 2026 · Draft', 'draft', 'page', doc(
      B.p('Everything I carry on a three-season trip, updated for this year.'),
      B.h2('Shelter'),
      B.list(['One-person tent, 1.1 kg', 'Quilt, rated to −5 °C', 'Closed-cell foam pad']),
      B.h2('Kitchen'),
      B.list(['Titanium pot and a spoon', 'Canister stove (the small one)']),
    ), { edited: '3 days ago', editedAt: '2026-10-06T10:00:00' }),
    item('trip-reports', 'Trip Reports', 'Mar 18, 2026 · Published', 'publish', 'page', doc(
      B.p('Every trip, newest first. Most are weekend loops within three hours of home.'),
    )),
    item('contact', 'Contact', 'Jan 4, 2026 · Published', 'publish', 'page', doc(
      B.p('The best way to reach me is a comment on the post you’re asking about. I read every one.'),
    )),
  ]

  // Both are the real app's output on the showcase site's local draft, copied verbatim: Make Shorter on the
  // opening paragraph (2026-12-06), then Evaluate on the whole post with that rewrite in place (2026-12-07).
  const ai = {
    shorter: {
      source: 'We left the trailhead well before sunrise, when the meadow was still grey and quiet and the lake below camp was still holding on to the last few stars, because the loop is thirty-one miles long and we wanted the long climb behind us before the afternoon storms.',
      result: 'We left the trailhead before sunrise, because the loop is thirty-one miles and we wanted the long climb behind us before the afternoon storms.',
    },
    evaluation: {
      summary: 'The post has vivid, concrete detail, a clear day-by-day structure, and a warm, understated voice. The packing lists and the closing line about returning in September give it a satisfying shape.',
      items: [
        'The opening sentence gives an illogical reason for leaving before sunrise. Tightening it would let the first paragraph set up the stakes cleanly.',
        "The 'By the numbers' section sits between the packing lists and the photos, far from the day-by-day account it summarizes. Moving it right after the Day 1-3 tabs would make the numbers easier to connect with the days they describe.",
        "The 'What I'd pack next time' subheading hangs under 'Next time' after a single sentence. Folding that content into the main section, or giving the ending one clear closing beat, would make the last section feel more finished.",
      ],
      counts: { fixes: 1, ideas: 1, facts: 0 },
    },
  }

  function resolve(html, lookup) {
    return html.replace(/\{\{media:([a-z0-9-]+):(id|src)\}\}/g, (_, key, field) => String(lookup(key)[field]))
  }

  return {
    site: { name: 'Slow Miles', host: 'slowmiles.example' },
    // The story's own day: the live demo dates saves with it, and its Continue Writing phrases are
    // relative to `now`, so every list agrees with "edited 30 minutes ago".
    today: 'Oct 9, 2026',
    now: '2026-10-09T20:12:00',
    media,
    // Upload order: the photo the media beat drops in goes last, so it is the newest item, first in
    // Quill's newest-first grid (the stage's and the seeded site's alike).
    uploads: [...media.filter(x => x.key !== post.dropMedia), m(post.dropMedia)],
    categories: ['Gear', 'Hiking', 'Photography', 'Trail Notes', 'Travel'],
    tags: ['alpine', 'backpacking', 'camping', 'lakes', 'maps', 'snow', 'summit', 'wildflowers'],
    post,
    posts,
    pages,
    drafts,
    ai,
    resolve,
  }
})()

if (typeof module !== 'undefined') module.exports = Story

# tn15property.com

Simple static website. Edit the text in `index.html`, then commit and push to `main`;
GitHub Pages publishes it. The old portal addresses redirect to the home page.

## YouTube videos

`.github/workflows/update-videos.yml` runs once a day and adds new videos from
@tn15property to the home page. To run it straight away: Actions > Update YouTube videos > Run workflow.

When a plot is sold, delete its `<li>` line from `index.html`. Videos listed in
`.github/videos-seen.txt` are never added again.

## Plot pages

Each page in `plots/` describes one plot for search engines. The daily update does not create these pages.
To add one, copy an existing page, change every detail (including the block of JSON at the top),
add its address to `sitemap.xml` and link it from its `<li>` in `index.html`.
When a plot is sold, also delete its page, its line in `sitemap.xml` and its links on the other plot pages.

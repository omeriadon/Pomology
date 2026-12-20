# Home page

Not built yet. This is the plan for the page that opens before you search.

## Where it goes

- **Home and Search are one page.** Before you type, it shows the hub below. Once you type, it shows results.
- **On the tab bar:** the detached button on the left, which is already there as Search. Tapping it opens the page.
- **In wide windows:** it sits at the top of the sidebar, above Devices.
- **Opened by links:** `pomology://search` and Spotlight's Search in App open the page with the text filled in. A `pomology://home` link would open the hub with nothing typed.

## What it shows before you search

Each section hides itself when it has nothing to show, so the page never has empty headings.

1. **X years ago today.** One item from the catalogue whose date matches today's day and month in an earlier year. Only real dates count: a device's release, an event, an operating system's release, or a beta build. Pick one at random per day, so it stays put while you're on the page. Show "3 years ago" or "2 weeks ago" as appropriate. If nothing matches, hide the section.
2. **Upcoming betas.** Beta timelines that haven't shipped a public build yet (`isPredicted`), with the next expected step where the data has one.
3. **Upcoming events.** The predicted and announced events from `upcomingEvents`, with their dates as written in the catalogue (for example "March 2027").
4. **Announced, not on sale yet.** Devices whose lifecycle status is Announced, so they're shown but not yet buyable. There are none in the catalogue right now, so this section stays hidden until one appears.
5. **Glossary word of the day.** One term per day, taken from `Data/Glossary/word-of-the-day.json`: the first term is the word on its `start` date, then the next each day, wrapping round. Every visit that day shows the same term. Tapping it opens the term's page.

## Rules

- Upcoming events and betas may be rumours and predictions. Label them as such, and don't treat them as facts. (The never-invent rule in AGENTS.md doesn't apply to upcoming events.)
- Every item is read from the catalogue. Nothing is hard-coded on the page.
- Use Australian spelling in visible text.
- One interface everywhere: lay the page out by window width, not by device.

## Open questions

- Should "X years ago today" show more than one item, with a tap to shuffle?
- Does word of the day also appear in the Spotlight results? The glossary is already indexed.
- Should the hub go into a widget later? (Widgets are already on the to-do list, so they'd reuse the same picks.)

## Implementation notes

- The data is already in `Catalogue`: `devices`, `events`, `upcomingEvents`, `betaTimelines`, `glossary`, `systems`.
- Date matching uses `CatalogueDates` so it respects the Australian date.
- The word of the day is worked out from the date each time the hub is built, so scrolling doesn't change it. Run `Tools/build_word_of_the_day.py` after adding glossary terms; it adds them to the end of the list and keeps the order of the rest.
- Photos come through `CatalogueImage` like every other list, with the same fallback symbols.

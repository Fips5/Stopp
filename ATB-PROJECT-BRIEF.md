# Stopp Norge and Stopp Journey
## ATB pilot concept brief · 21 December 2026

### What exists today

**Stopp Norge** is a Garmin Connect IQ prototype for finding stops and airports, viewing departure boards, opening a bus line's stop list, and saving stops as Favorites, Home, or Work. Its Norway data comes from Entur, which includes AtB services. The departure board distinguishes real-time estimates from scheduled times when the feed provides that information. Stockholm and Berlin are additional prototype connectors.

**Stopp Journey** is a separate Venu 2 and Venu 2 Plus experiment. It can plan a direct bus journey in Norway, show walking directions and the journey's stops and times, and let the rider follow the trip on the watch. Journey progress is currently manual. The browser preview uses sample data and times.

### What Google Maps does today

The Journey prototype sends the selected start and destination to a Google Maps transit link on the phone. Garmin Connect sends a phone notification that the rider taps to open; the trip results stay open on the watch so the rider can also follow an Entur trip in Stopp Journey. It cannot read an existing route or live session from the Google Maps app, and Google Maps may choose a different bus. The results also include an AtB ticket-options link sent to the phone. AtB's public page does not preselect this journey or fare in its app. For an ATB pilot, the dependable watch data comes from the selected Entur trip.

Entur's Journey Planner covers Norway-wide public transport and real-time feeds; its vehicle-position service can supply live locations when an operator provides them. This supports per-stop updates, but reliable arrival and get-off alerts depend on feed quality and watch or phone location. Transfers, automatic stop matching, and disruption handling need more work than the current direct-bus prototype.

### ATB ticketing and Garmin Pay

Garmin Pay is a contactless bank-card wallet set up through Garmin Connect. Apple Pay or Google Pay accounts do not link into Garmin Pay; a rider can separately add the same underlying card if its issuer supports Garmin Pay.

That card payment is different from buying an AtB digital ticket in our app. AtB says mobile tickets must be purchased before boarding and shown in the AtB app during inspection. Its current guidance says bank cards can be used on the tram and blue regional buses with terminals; green city buses require a ticket bought in advance. AtB's app guidance also lists Apple Pay in a purchase flow.

I found public AtB/Entur journey and real-time data, but no documented public AtB ticket-sale API. Selling an AtB ticket from a third-party watch app would need AtB's approval, a supported ticketing/payment integration, and an agreed way to issue and validate the ticket. A first discussion should ask AtB about those interfaces and whether its existing terminals accept Garmin Pay for the card-payment routes.

### Suggested pilot sequence

1. Make Trondheim the first-class route and stop experience, using Entur/AtB data and clearly labeling live versus scheduled times.
2. Add transfers, fresh stop-by-stop estimates, delay changes, and safe get-off prompts, with a phone companion to share a chosen trip to the watch.
3. Ask AtB to scope a ticketing pilot. Keep Garmin Pay terminal acceptance as a separate option from issuing AtB app tickets.

### Demo and release files

- Browser previews: `demo/index.html` and `journey/demo/index.html`
- Store packages: `bin/store/Stopp-Norge-Demo-Journey-Update.iq` for the existing Stopp Norge Demo listing; `bin/store/Stopp-Journey-Venu-2-Series.iq` for a separate listing
- The route demo is a prototype, not a promise of production-grade tracking or ticket sales.

### Sources

- [Entur open APIs](https://developer.entur.no/apis/open) and [Journey Planner data sources](https://developer.entur.no/docs/open-services/journey-planner)
- [Google Maps URLs](https://developers.google.com/maps/documentation/urls/get-started) and [Google Routes transit response](https://developers.google.com/maps/documentation/routes/transit-route)
- [Garmin Pay setup](https://support.garmin.com/en-MY/?faq=YYIHBfWiIW0lk9t1hDYUC6&response_list=11)
- [AtB ticket control](https://www.atb.no/billettkontroll/) and [AtB payment methods](https://www.atb.no/billett/)
- [AtB app purchase guidance](https://www.atb.no/forside/aktuelt/na-kan-du-kjope-billett-til-andre-i-atb-appen)

# Stopp Norge

Stopp Norge is a Garmin Connect IQ watch app prototype for finding public transit stops and checking departures in Norway, Stockholm, and Berlin.

[Stopp Journey](journey/README.md) is the separate Venu 2 experiment for bus trips and walking instructions.

## Try the demo

Open [demo/index.html](demo/index.html) in a browser. It starts with sample departures from Prinsens gate in Trondheim and works offline.

1. Search for **Solsiden**, then select a result to see the departure table. Each row shows the line, destination, platform when provided, departure time, and countdown. Use **On-screen keyboard** to try the phone keypad. Tap **Æ Ø Å** repeatedly to cycle through the three letters.
2. Select a line number to open that trip's stops. Scroll up or down to see the whole sequence. **Your stop** identifies where you opened the departure. The highlighted row shows the stop nearest the bus when GPS is available, or the next timed stop otherwise.
3. Select **Change city** and choose **Oslo**, **Stockholm**, or **Berlin**. Try **Jernbanetorget**, **Odenplan**, or **Alexanderplatz**. Use **Stop map** to see the selected stop relative to the search origin.
4. Turn on **Live data** for current departures. The board distinguishes real-time predictions from scheduled times. Use **↻** to fetch new departures. **Nearby stops** shows the closest first based on straight-line distance from the city centre or **Use my location**.

Select the star on the watch preview to add a stop to **Favorites**, or set it as **Home** or **Work**. Reopen it from **Saved stops**. Sample and live stops are saved in separate lists in the browser.

The preview includes six sample cities. Live city search accepts other Norwegian towns and cities. If the browser restricts location access for a local file, run `py -m http.server 8000 --directory demo` from the project and open `http://localhost:8000`.

## Run the watch app

The native project starts at [monkey.jungle](monkey.jungle). [manifest.xml](manifest.xml) lists candidate products from the Forerunner, fēnix, epix, Venu and vívoactive families. The app uses a multi-tap keypad and a departure board. Verify each candidate before advertising support. Test at least a small button-only watch, a round AMOLED model, and a rectangular Venu Sq 2.

### Open a simulator from File Explorer

Double-click the launcher for the watch you want. The launcher builds when the sources change, switches the Garmin simulator to that model, and confirms that the home screen drew. Leave the launcher console open while you use the simulator.

| Watch | Launcher | Personal USB build |
| --- | --- | --- |
| Venu 3 | [Run-Venu-3-Simulator.cmd](Run-Venu-3-Simulator.cmd) | [Venu 3 PRG](bin/personal/Venu-3/StoppNorge.prg) |
| Venu 2 Plus | [Run-Venu-2-Plus-Simulator.cmd](Run-Venu-2-Plus-Simulator.cmd) | [Venu 2 Plus PRG](bin/personal/Venu-2-Plus/StoppNorge.prg) |
| Venu 2 | [Run-Venu-2-Simulator.cmd](Run-Venu-2-Simulator.cmd) | [Venu 2 PRG](bin/personal/Venu-2/StoppNorge.prg) |
| Venu Sq 2 | [Run-Venu-Sq-2-Simulator.cmd](Run-Venu-Sq-2-Simulator.cmd) | [Venu Sq 2 PRG](bin/personal/Venu-Sq-2/StoppNorge.prg) |
| Forerunner 265 | [Run-Forerunner-265-Simulator.cmd](Run-Forerunner-265-Simulator.cmd) | [Forerunner 265 PRG](bin/personal/Forerunner-265/StoppNorge.prg) |
| Forerunner 245 | [Run-Forerunner-245-Simulator.cmd](Run-Forerunner-245-Simulator.cmd) | [Forerunner 245 PRG](bin/personal/Forerunner-245/StoppNorge.prg) |

1. Select **More → Sample departures** and choose a stop for the offline demo. On a button-only watch, **Up** and **Down** move the highlight and **Start** selects.
2. On a stop board, press the **upper-right watch button** or tap **Save**. Choose **Add to favorites**, **Set as Home**, or **Set as Work**. Open **Saved stops** from the home screen to return to it. Offline saves appear under **Demo saved stops**.
3. Tap a departure row to open its route when trip details are available. On the Forerunner 245, highlight a row, hold **Up** for the menu, and choose **View route**.
4. Choose **Change city** on the home screen. Use **Nearby stops** to see the closest stops first or **Search stops** to enter a name. Repeat a key to cycle its letters, including **Æ Ø Å**. Pause before entering a second letter on the same key. Use **123** for numbers. On button-only watches, use **Up** and **Down** to choose a key and **Start** to press it.

Each launcher closes the previous run of the active Garmin simulator so only one model uses the local connection. App diagnostics and separate emulated storage are in `.local/simulator/<device>/`.

To verify startup from PowerShell, run a launcher with `-SmokeTest`, for example `./Run-Venu-3-Simulator.cmd -SmokeTest`. This checks that Garmin ran the app and drew its first screen, then closes the simulator.

### Run from VS Code

To build and run the latest source in VS Code, open **Run and Debug**, choose **Stopp Norge - Venu 3** or **Stopp Norge - Choose a watch**, and click the green play button. This workspace uses the local demo key for simulator builds.

1. In [Garmin’s SDK Manager](https://developer.garmin.com/connect-iq/sdk/), sign in and download the device profile for the watch you want to test. Use Connect IQ SDK 9.3 or newer for the current target list.
2. Open this folder in VS Code with [Garmin’s Monkey C extension](https://marketplace.visualstudio.com/items?itemName=garmin.monkey-c). Use **Monkey C: Generate a Developer Key** and keep the key private. Back up the same release key for future updates.
3. Open [source/TransitApp.mc](source/TransitApp.mc), choose **Run → Run Without Debugging** (**Ctrl+F5** on Windows), and select a watch such as **Venu 3**. To switch watches, stop the current run and repeat this step. If a watch is missing, install its device profile in **Monkey C: Open SDK Manager** and check that the watch is listed in the manifest.
### Install the personal demo on a watch

1. Pick the `StoppNorge.prg` from the matching model folder under `bin/personal/`, or generate one with **Monkey C: Build for Device** in VS Code. The [Venu 2 Plus PRG](bin/personal/Venu-2-Plus/StoppNorge.prg) uses the exact `venu2plus` target. USB sideloading requires no store submission or merchant account. [Garmin’s sideloading guide](https://developer.garmin.com/connect-iq/connect-iq-basics/your-first-app/)
2. Connect the watch with a USB data cable. In Windows File Explorer, open the watch under **This PC**, then open **Internal Storage → GARMIN → APPS** and copy the PRG there. If the Venu 2 Plus only charges, hold the lower-right **Back** button and check **Settings → System → USB Mode**. Select **MTP** and reconnect. [Venu 2 Plus system settings](https://www8.garmin.com/manuals/webhelp/GUID-A17FE8AC-DA32-4494-ABD1-AD1A388CC0C0/EN-US/GUID-CE4F91AB-1F4F-4AE3-8937-CBB98C4C6442.html)
3. Disconnect the watch. From the watch face, press the upper-right **Action** button, scroll through the apps and activities, and select **Stopp Norge**. Open **More → Sample departures** first. Next, with the watch paired to Garmin Connect, try **Nearby stops**, a search for **Prinsens gate**, and **More → Use GPS** outdoors. [Venu 2 Plus app list instructions](https://www8.garmin.com/manuals/webhelp/GUID-A17FE8AC-DA32-4494-ABD1-AD1A388CC0C0/EN-GB/GUID-6C67FF47-D375-4CCE-BD8B-38AA6DFC0F9E.html)

Personal test builds use the local demo key. Use your own release key for store submissions.

## Data and coverage

- **Norway** uses Entur for stop and airport lookup, departure boards, trip stops, and recent vehicle positions where available. Entur includes AtB in Trondheim and Ruter in Oslo. Nearby bus searches cover a 2 km radius. [Entur Geocoder v3](https://developer.entur.no/docs/open-services/geocoder) · [Entur Journey Planner v3](https://developer.entur.no/apis/graphql/journey-planner/query/stopPlace)
- **Stockholm** uses SL for stop search and bus departures over the next 15 minutes. Choose **Search stops** on the watch. The browser also supports Nearby stops using a temporary in-memory copy of the stop catalogue. The departure feed provides countdowns without a per-trip stop list. [SL Journey Planner](https://www.trafiklab.se/api/our-apis/sl/journey-planner-2/) · [SL Transport](https://www.trafiklab.se/api/our-apis/sl/transport/) · [SL licence](https://www.trafiklab.se/api/other-apis/sl/licence/)
- **Berlin** uses the community-hosted BVG REST feed for nearby stops, stop search, and live and scheduled bus departures. The browser shows full trip stop lists and highlights the next stop by time. A watch shows the trip list when the response fits Garmin’s limit and gives a message when it is too large. The physical-watch connection still needs testing, particularly on older firmware. [BVG REST](https://github.com/derhuerst/bvg-rest) · [Garmin response limits](https://developer.garmin.com/connect-iq/api-docs/Toybox/Communications.html)
- Entur requests carry the demo client identifier `stoppnorge-garmin-demo`. Use a stable publisher-specific `ET-Client-Name` before release. The watch keeps the chosen city and saved stops across launches and uses a GPS fix in memory for the current session.

Contains data from Entur AS under the [Norwegian Licence for Open Government Data 2.0](https://data.norge.no/nlod/en/2.0). Departure data is filtered and presented as countdowns. [Entur data terms](https://developer.entur.no/terms-of-service#data-and-licensing)

## Publish on Connect IQ

1. Test live departures, GPS opt-in, saved stops, and recovery from a lost phone connection on the physical Venu 2 Plus. Use **Monkey C: Edit Products** in VS Code to select the watches that passed the tests. The development manifest includes additional candidate devices. [Garmin device setup](https://developer.garmin.com/connect-iq/connect-iq-basics/your-first-app/)
2. Open the Command Palette with **Ctrl+Shift+P** and run **Monkey C: Generate a Developer Key**. Set **Monkey C: Developer Key Path** to your release key, keep a private backup, and reuse the key and manifest app ID for every public update. Run **Monkey C: Export Project**, go through the wizard, and save the `.iq` file. [Key setup](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/) · [Garmin submission instructions](https://developer.garmin.com/connect-iq/submit-an-app/)
3. Sign in to the developer dashboard with the account that should own the app. Select **Upload an App** and choose the exported `.iq`. Once Garmin validates it, fill in the description, support contact, privacy-policy URL, and images. Submit the listing for Garmin review. You can preview it while Garmin reviews it. The public listing appears after approval. [Developer dashboard](https://apps-developer.garmin.com/developer/dashboard) · [Upload an App](https://apps.garmin.com/en-US/developer/upload) · [Review guidelines](https://developer.garmin.com/connect-iq/articles/app-review-guidelines/Overview.html)

Before exporting a public package, set an app-identifying production `ET-Client-Name`, publish the privacy notice with your contact information, and settle coverage for the included feeds. Entur permits commercial use with attribution and a licence link. For Stockholm, register and accept Trafiklab’s SL licence terms and credit Trafiklab.se. The Berlin demo uses a community gateway to BVG. Production terms for that gateway and the underlying data are unverified. A Norway-first listing needs a Norway-only build. To include Berlin, confirm production rights or switch to an approved source and retest. [Entur terms](https://developer.entur.no/terms-of-service) · [SL licence](https://www.trafiklab.se/api/other-apis/sl/licence/) · [Berlin gateway](https://v6.bvg.transport.rest/) · [Official VBB access](https://unternehmen.vbb.de/digitale-services/api/)

### Customize the store listing

- Upload the [500 × 500 store icon](store/store-icon.png) in **Cover Image & Icons**. Use the optional [1440 × 720 Norwegian hero](store/store-hero-no.png) in the hero image field. Both PNGs use sRGB. Garmin provides the page layout. [Garmin’s asset guidelines](https://developer.garmin.com/brand-guidelines/connect-iq/) · [Cover Image & Icons](https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/get-your-app-ready-for-the-updated-connect-iq-on-device-store)
- Lead the screenshots with the departure table, then show Nearby stops, a trip stop list, and Saved stops. Use the actual watch screens. In the Garmin simulator open **File → Save Screen Capture** on each screen. Follow the size and count limits shown in the upload form. [Garmin simulator capture](https://forums.garmin.com/developer/connect-iq/i/bug-reports/screenshot-with-the-shortcut-ctrl-s-doesn-t-work-in-simulator)

### Norwegian store description draft for a Norway-first launch

> **Se når bussen går, rett på håndleddet.**
>
> Stopp Norge finner holdeplasser i nærheten og viser linje, retning og minutter til avgang. Søk etter en holdeplass, eller lagre stoppene du bruker mest som Favoritt, Hjem eller Jobb. Trykk på en avgang for å se stoppene på ruten når de er tilgjengelige.
>
> Appen bruker kollektivdata fra Entur for Norge, blant annet AtB i Trondheim og Ruter i Oslo. Sanntid vises når operatøren leverer det. Ellers vises rutetiden. Oppdaterte avganger krever nettilgang via klokken og Garmin Connect på en tilkoblet telefon. Appens menyer er på engelsk.
>
> Inneholder data fra Entur AS under [Norsk lisens for offentlige data (NLOD) 2.0](https://data.norge.no/nlod/no/2.0). Dataene er filtrert og bearbeidet for visning på klokken.

### Charge for the app

- A free listing uses the standard submission flow. Garmin's merchant fee applies if you activate its checkout. For a paid launch, select **Merchant Account → Set Up Merchant Account** in the dashboard, complete identity and tax verification, and wait for approval. Norway is supported for sellers and buyers. Garmin lists the Venu 2 Plus as eligible for paid apps. [Merchant onboarding](https://developer.garmin.com/connect-iq/monetization/merchant-onboarding/) · [Eligible devices and buyer countries](https://developer.garmin.com/connect-iq/monetization/app-sales/)
- Garmin charges **US$100 per year**, non-refundable, and **15% of the price before sales tax**. At a hypothetical US$4 before tax you keep US$3.40 before other deductions, so **30 sales** cover the annual fee. Hosting, currency conversion, taxes, and refunds can affect what you take home. [Merchant fee](https://developer.garmin.com/connect-iq/monetization/merchant-onboarding/) · [Purchase breakdown](https://developer.garmin.com/connect-iq/monetization/app-sales/)
- After merchant approval, select **Yes, through Garmin CIQ merchant account** when uploading the app and choose a price tier. Converting an approved free listing to paid triggers a new review and requires existing users to buy the app to keep using it. Use the private USB install for a personal trial while deciding on the public price. [App sales and reviews](https://developer.garmin.com/connect-iq/monetization/app-sales/)

### Privacy notice draft

Fill in the publisher name and contact. Match the provider names and data handling to the build you submit before publishing the notice and adding its URL to the listing. [Garmin developer agreement](https://developer.garmin.com/downloads/connect-iq/sdks/agreement.html)

> Stopp Norge is operated by [publisher name]. Contact [privacy email] for questions or requests about your data. The publisher is responsible for how Stopp Norge processes data. Garmin provides the platform. The app sends search terms and transit identifiers to the provider for your selected city. Entur provides Norway data, SL provides Stockholm data, and the community-hosted BVG REST service provides Berlin data. If you choose **Use GPS → Share my location**, the app obtains your watch position and sends it to the named service to find nearby stops. In Norway, Entur can also receive the position with stop searches and airport lookups. The app keeps the position in memory for these lookups until you choose a city or close the app. The chosen city and saved stops are stored on the watch for the next launch. The app can reach the transit feeds through Garmin Connect on your paired phone. The app has no publisher-operated server or app account. [Entur terms](https://developer.entur.no/terms-of-service#privacy-and-personal-data) · [SL data licence](https://www.trafiklab.se/api/other-apis/sl/licence/) · [BVG REST](https://github.com/derhuerst/bvg-rest)

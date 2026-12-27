# Stopp Journey

This separate Connect IQ app shares Stopp Norge's stop finder and screen styles. It uses its own Garmin app ID, saved data, simulator folders, and USB build, so you can install it alongside Stopp Norge.

## Try it

1. Open the [browser preview](demo/index.html) for the sample trip or double-click the [Venu 2 simulator launcher](../Run-Venu-2-Journey-Simulator.cmd) or [Venu 2 Plus simulator launcher](../Run-Venu-2-Plus-Journey-Simulator.cmd). Choose **Try a demo trip** on the watch.
2. To install on a physical watch, copy the matching [Venu 2 PRG](../bin/journey/personal/Venu-2/StoppJourney.prg) or [Venu 2 Plus PRG](../bin/journey/personal/Venu-2-Plus/StoppJourney.prg) into `GARMIN/APPS` over USB. Then open **Stopp Journey** from the watch's app list. [Garmin sideloading guide](https://developer.garmin.com/connect-iq/connect-iq-basics/your-first-app/)
3. Choose **Plan a bus trip**. Use the city centre, search for a start address, place or stop, or explicitly share a GPS fix with Entur for the current plan. Search for a destination address, place or stop. Pick a direct bus from the results. Live planning needs connectivity through Garmin Connect.
4. Follow the walk to the boarding stop and check its countdown. Tap **Board bus** to confirm the line and direction, then **On board** when you get on. Tap **Next stop** as you travel. The highlighted stop and remaining count follow your confirmations. The app shows when to get off and the street directions for the final walk.

The app asks Entur for up to two options and shows the direct bus trips it receives. Trips with transfers may take more than one bus and are outside this prototype. The selected bus's timestamps refresh while you view the journey. The screen distinguishes live estimates, older estimates and scheduled times. The destination ETA includes the estimated final walk. Use **Resume trip** after backing out to check a stop or another screen. The active trip stays in memory while the app is running.

## Google Maps

**Open in Google Maps** in the trip results sends the chosen start and destination to a Garmin Connect phone notification. Tap the notification to open the transit directions on the phone; Google Maps opens when it is installed and available for the link. The trip results stay open on the watch, so you can then choose an Entur bus and follow its stop times in Stopp Journey. Google Maps may choose a different bus. Stopp Journey continues to show its Entur trip because Google Maps does not send its active route back to this app. The phone must be paired over Bluetooth and the notification accepted. [Google Maps URLs](https://developers.google.com/maps/documentation/urls/get-started) · [Garmin phone web links](https://developer.garmin.com/connect-iq/api-docs/Toybox/Communications.html#openWebPage-instance_function)

**AtB ticket options** sends a Garmin Connect phone notification to AtB's official ticket page. The page explains the available purchase routes, including the AtB app and SMS tickets, and the trip results stay open on the watch. The current public link does not preselect the journey or fare in the AtB app. The phone must be paired over Bluetooth and the notification accepted. [AtB ticket options](https://www.atb.no/en/ticket/) · [AtB app](https://www.atb.no/en/app-atb/)

Entur supplies the bus journey, stop calls and walking instructions for Norway. Progress through boarding, stops and turns is controlled on the watch in this version. Automatically tracking trip progress would require our own navigation data and position matching, with manual confirmation when the position is uncertain. A future phone companion can use the Garmin Mobile SDK to send that data to the watch. [Entur Journey Planner](https://developer.entur.no/apis/graphql/journey-planner/query/trip) · [Entur walking instructions](https://developer.entur.no/apis/graphql/journey-planner/object/PathGuidance) · [Garmin Mobile SDK](https://developer.garmin.com/connect-iq/core-topics/mobile-sdk-for-android/)

Contains data from Entur AS under the [Norwegian Licence for Open Government Data 2.0](https://data.norge.no/nlod/en/2.0). Trip data is filtered and adapted for display.

## Connect IQ Store packages

Use [Stopp-Norge-Demo-Journey-Update.iq](../bin/store/Stopp-Norge-Demo-Journey-Update.iq) on the existing **Stopp Norge Demo** listing. Its [build configuration](../store/demo/monkey.jungle) keeps that listing's app ID and Norway-only coverage while adding the Journey screens and Venu 2 support.

Use [Stopp-Journey-Venu-2-Series.iq](../bin/store/Stopp-Journey-Venu-2-Series.iq) to create a separate **Stopp Journey** listing. Keep the original signing key and the matching app ID for each listing's updates. [Garmin signing-key guidance](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/)

import Toybox.Application.Storage;
import Toybox.Lang;

class SavedStops {
    var home = null;
    var work = null;
    var favorites = [];
    private var _key;
    private const LIMIT = 20;

    function initialize(key) {
        _key = key;
        var stored = Storage.getValue(_key);
        if (!(stored instanceof Dictionary)) { return; }
        home = restore(stored["home"]);
        work = restore(stored["work"]);
        var places = stored["favorites"];
        if (places instanceof Array) {
            for (var i = 0; i < places.size() && favorites.size() < LIMIT; i += 1) {
                var place = restore(places[i]);
                if (place != null && !hasFavorite(place)) { favorites.add(place); }
            }
        }
    }

    function restore(value) {
        if (!(value instanceof Array) || value.size() != 5 ||
            !(value[0] instanceof String) || value[0].length() == 0 || !(value[1] instanceof String)) {
            return null;
        }
        var place = new TransitPlace(value[0], value[1], value[2], value[3]);
        place.city = value[4];
        return place;
    }

    function storedPlace(place) {
        return place == null ? null : [place.id, place.name, place.lat, place.lon, place.city];
    }

    function matches(saved, place) {
        return saved != null && saved.id.equals(place.id);
    }

    function hasFavorite(place) {
        for (var i = 0; i < favorites.size(); i += 1) {
            if (matches(favorites[i], place)) { return true; }
        }
        return false;
    }

    function contains(place) {
        return matches(home, place) || matches(work, place) || hasFavorite(place);
    }

    function hasAny() {
        return home != null || work != null || favorites.size() > 0;
    }

    function change(place, action) {
        if (action == :favorite) {
            var removing = hasFavorite(place);
            if (!removing && favorites.size() >= LIMIT) {
                return "Favorites full";
            }
            var next = [];
            for (var i = 0; i < favorites.size(); i += 1) {
                if (!matches(favorites[i], place)) { next.add(favorites[i]); }
            }
            if (!removing) { next.add(place); }
            persist(home, work, next);
            return removing ? "Favorite removed" : "Favorite saved";
        }
        if (action == :home) {
            var clear = matches(home, place);
            persist(clear ? null : place, work, favorites);
            return clear ? "Home removed" : "Home saved";
        }
        var clear = matches(work, place);
        persist(home, clear ? null : place, favorites);
        return clear ? "Work removed" : "Work saved";
    }

    function persist(nextHome, nextWork, nextFavorites) {
        var records = [];
        for (var i = 0; i < nextFavorites.size(); i += 1) {
            records.add(storedPlace(nextFavorites[i]));
        }
        Storage.setValue(_key, {
            "home" => storedPlace(nextHome), "work" => storedPlace(nextWork), "favorites" => records
        });
        home = nextHome;
        work = nextWork;
        favorites = nextFavorites;
    }
}

#pragma once
#include <algorithm>
#include <cmath>

enum class Scene { Desk, Disco, Swim, Slack, Lounge, Snack, Meltdown, Fight };
enum class SceneResponse { None, Faster, Slower, Splash, Caught, Rock, Bite, Coffee, Scuffle };

// Entertainment runs on its own clock; keyboard/work rhythm keeps listening.
struct Scenes {
    Scene selected = Scene::Desk;
    bool touring = false, fast = false;
    double started = 0, eventSince = -1, eventUntil = -1, nextScene = 0;
    int bites = 0;
    static constexpr double tourPeriod = 20., caughtDuration = 4.;

    void select(Scene next, double now) {
        selected = next; started = now; touring = false; fast = false;
        eventSince = eventUntil = -1; bites = 0;
    }
    void tour(double now) {
        select(Scene::Disco, now); touring = true; nextScene = now + tourPeriod;
    }
    bool update(double now) {
        if (!touring || now < nextScene) return false;
        int steps = 1 + int(std::floor((now-nextScene)/tourPeriod));
        Scene next = Scene(1 + (int(selected)-1+steps)%int(Scene::Fight));
        double start = nextScene + (steps-1)*tourPeriod;
        select(next, start); touring = true; nextScene = start + tourPeriod;
        return true;
    }
    bool eventActive(double now) const { return now >= eventSince && now < eventUntil; }
    bool caught(double now) const { return selected == Scene::Slack && eventActive(now); }
    Scene visible(double now) const { return caught(now) ? Scene::Desk : selected; }
    double age(double now) const { return std::max(0., now-started); }
    double rate(double now) const {
        return selected == Scene::Disco ? (fast ? 10. : 5.) :
               selected == Scene::Lounge ? (eventActive(now) ? 8. : 2.) :
               selected == Scene::Fight ? (eventActive(now) ? 10. : 4.) : 4.;
    }
    SceneResponse tap(double now) {
        if (selected == Scene::Desk) return SceneResponse::None;
        if (caught(now)) return SceneResponse::Caught;
        eventSince = now;
        switch (selected) {
            case Scene::Disco:
                fast = !fast; started = now;
                return fast ? SceneResponse::Faster : SceneResponse::Slower;
            case Scene::Swim: eventUntil = now+1.8; return SceneResponse::Splash;
            case Scene::Slack: eventUntil = now+caughtDuration; return SceneResponse::Caught;
            case Scene::Lounge: eventUntil = now+2.5; return SceneResponse::Rock;
            case Scene::Snack: eventUntil = now+1.8; ++bites; return SceneResponse::Bite;
            case Scene::Meltdown: select(Scene::Desk, now); return SceneResponse::Coffee;
            case Scene::Fight: started = now; eventUntil = now+2.; return SceneResponse::Scuffle;
            case Scene::Desk: break;
        }
        return SceneResponse::None;
    }
};

inline const char *sceneKey(Scene s) {
    switch (s) {
        case Scene::Disco: return "disco";
        case Scene::Swim: return "swim";
        case Scene::Slack: return "slack";
        case Scene::Lounge: return "lounge";
        case Scene::Snack: return "snack";
        case Scene::Meltdown: return "meltdown";
        case Scene::Fight: return "fight";
        case Scene::Desk: return "desk";
    }
    return "desk";
}

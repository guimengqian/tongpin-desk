#pragma once
#include <algorithm>
#include <cmath>

enum class Trick { None, Pet, Bump, Biscuit, Nudge, Coffee };
enum class Round { Off, Aim, Flight, Result };
enum class Sticker { Plain, Paw, Bone, Plane };

// Only the collection survives a relaunch. Reactions and games are short-lived.
struct StickerCollection {
    bool bumped = false;
    int biscuits = 0, best = -1;
    Sticker worn = Sticker::Plain;

    bool owns(Sticker s) const {
        switch (s) {
            case Sticker::Plain: return true;
            case Sticker::Paw: return bumped;
            case Sticker::Bone: return biscuits >= 3;
            case Sticker::Plane: return best == 3;
        }
        return false;
    }
};

struct Play {
    Trick trick = Trick::None;
    Round round = Round::Off;
    StickerCollection collection;
    double since = 0, shotOffset = 0;
    int shots = 0, score = 0;
    unsigned hitMask = 0;
    bool hit = false;

    // The gesture and the following few seconds at work have separate lifetimes.
    static constexpr double nudgeDuration = 1.55, coffeeDuration = 3.85, workDuration = 5.;
    double workStart = -1;
    double workAge(double now) const {
        double age = now-workStart;
        return workStart >= 0 && age >= 0 && age < workDuration ? age : -1;
    }
    void clear() { trick = Trick::None; round = Round::Off; workStart = -1; }
    bool react(Trick next, double now) {
        if (round != Round::Off || (trick != Trick::None && now-since < .45)) return false;
        if (trick == Trick::Coffee && now-since < coffeeDuration) return false;
        if (trick == Trick::Nudge && next == trick && now-since < nudgeDuration) return false;
        workStart = -1;
        trick = next; since = now;
        if (next == Trick::Bump) collection.bumped = true;
        if (next == Trick::Biscuit) collection.biscuits = std::min(3,collection.biscuits+1);
        return true;
    }
    void start(double now) {
        clear(); round = Round::Aim; since = now;
        shots = score = 0; hitMask = 0; hit = false;
    }
    double power(double now) const {
        double period = 2.4 - shots*.14;
        return 1-std::abs(2*std::fmod(std::max(0.,now-since),period)/period-1);
    }
    double center() const {
        constexpr double centers[] = {.64,.36,.70};
        return centers[std::min(shots,2)];
    }
    static constexpr double radius = .13;
    bool shoot(double power, double now) {
        if (round != Round::Aim) return false;
        const double delta = std::clamp(power,0.,1.) - center();
        hit = std::abs(delta) <= radius;
        shotOffset = hit ? 0 : std::copysign(95 + 120*std::abs(delta),delta);
        if (hit) {
            ++score;
            hitMask |= 1u << shots;
        }
        ++shots;
        round = Round::Flight; since = now;
        return true;
    }
    void update(double now) {
        const double age=now-since;
        if (trick == Trick::Coffee || trick == Trick::Nudge) {
            double duration = trick == Trick::Coffee ? coffeeDuration : nudgeDuration;
            if (age >= duration) { workStart = since + duration; trick = Trick::None; }
        } else if (trick != Trick::None && age>=2.4) trick=Trick::None;
        if (round==Round::Aim && age>=25) clear();
        if (round==Round::Result && age>=3.4) clear();
        if (round!=Round::Flight || age<1.05) return;
        since=now;
        if (shots<3) round=Round::Aim;
        else {
            round=Round::Result;
            collection.best=std::max(score,collection.best);
        }
    }
};

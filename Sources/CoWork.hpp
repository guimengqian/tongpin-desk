#pragma once
#include <algorithm>
#include <cmath>

enum class CoWorkPhase { Off, Work, Rest, Ready };
enum class CoWorkEvent { None, Completed, Rested, Interrupted };

// Explicitly started co-working time, not a measure of keyboard activity.
// A missed observation gap pauses the clock instead of crediting sleep time.
struct CoWork {
    CoWorkPhase phase = CoWorkPhase::Off;
    bool paused = false;
    int minutes = 25;
    double remaining = 0, last = 0;
    static constexpr double restSeconds = 300;

    bool active() const { return phase == CoWorkPhase::Work || phase == CoWorkPhase::Rest; }
    bool start(int duration, double now) {
        if (active() || !std::isfinite(now) || (duration != 15 && duration != 25 && duration != 45)) return false;
        minutes = duration; phase = CoWorkPhase::Work; paused = false;
        remaining = duration * 60.; last = now;
        return true;
    }
    void stop() { phase = CoWorkPhase::Off; paused = false; remaining = 0; }
    void pause() { if (active()) paused = true; }
    bool resume(double now) {
        if (!active() || !paused || !std::isfinite(now)) return false;
        paused = false; last = now; return true;
    }
    CoWorkEvent tick(double now) {
        if (!active() || paused) return CoWorkEvent::None;
        if (!std::isfinite(now) || now < last || now - last > 5) {
            paused = true;
            return CoWorkEvent::Interrupted;
        }
        double elapsed = now - last; last = now;
        remaining = std::max(0., remaining - elapsed);
        if (remaining > 0) return CoWorkEvent::None;
        if (phase == CoWorkPhase::Work) {
            phase = CoWorkPhase::Rest; remaining = restSeconds;
            return CoWorkEvent::Completed;
        }
        phase = CoWorkPhase::Ready;
        return CoWorkEvent::Rested;
    }
    double progress() const {
        if (!active()) return phase == CoWorkPhase::Ready ? 1 : 0;
        return std::clamp(1 - remaining / (phase == CoWorkPhase::Work ? minutes * 60. : restSeconds), 0., 1.);
    }
};

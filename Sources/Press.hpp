#pragma once
#include <algorithm>
#include <array>

enum class Edition { Draft, Voices, Records, Both };

struct Issue {
    static constexpr double needed = 12;
    double voices = 0, records = 0;
    Edition edition = Edition::Draft;
    Edition partner = Edition::Draft;
    bool started = false;

    unsigned evidence() const { return (voices >= needed ? 1u : 0u) | (records >= needed ? 2u : 0u); }
    bool canPrint(Edition choice) const {
        const auto mask = unsigned(choice);
        return started && edition == Edition::Draft && mask >= 1 && mask <= 3 && (evidence() & mask) == mask;
    }
    Edition missingLead() const {
        switch (evidence()) {
            case 1: return Edition::Records;
            case 2: return Edition::Voices;
            default: return Edition::Draft;
        }
    }
};

struct Press {
    std::array<Issue,3> issues{};
    double voiceUntil = -1, recordUntil = -1;
    int current() const {
        for (int i=0; i<int(issues.size()); ++i)
            if (issues[i].edition == Edition::Draft) return i;
        return int(issues.size());
    }
    Edition usualBeat(int before) const {
        while (before>0) {
            const Edition beat=issues[--before].partner;
            if (beat!=Edition::Draft) return beat;
        }
        return Edition::Draft;
    }
    void interrupt() { voiceUntil = recordUntil = -1; }
    bool start() {
        const int i=current();
        if (i==3 || issues[i].started) return false;
        issues[i].started=true;
        interrupt();
        return true;
    }
    bool assignPartner() {
        const int i=current();
        if (i==3) return false;
        Issue &s=issues[i];
        const Edition lead=s.missingLead();
        if (!s.started || lead==Edition::Draft || s.partner!=Edition::Draft) return false;
        s.partner=lead;
        return true;
    }
    bool publish(Edition edition) {
        const int i=current();
        if (i==3 || !issues[i].canPrint(edition)) return false;
        issues[i].edition=edition;
        interrupt();
        return true;
    }
    // Each sample spends at most one interval of active time. A single input
    // cannot finish a lead, even if the app sleeps or the counter jumps.
    bool observe(double now, double dt, bool keys, double keyAge, bool scrolls, double scrollAge) {
        const int i=current();
        if (i==3 || !issues[i].started || dt<=0 || dt>.5) { interrupt(); return false; }
        if (keys) voiceUntil=now-keyAge+2.5;
        if (scrolls) recordUntil=now-scrollAge+5.;
        const bool writing=voiceUntil>=now, reading=recordUntil>=now;
        if (!writing && !reading) return false;
        Issue &issue=issues[i];
        const bool latestIsKey=voiceUntil-2.5>=recordUntil-5.;
        Edition lead=writing && (!reading || latestIsKey) ? Edition::Voices : Edition::Records;
        if (issue.partner!=Edition::Draft) lead=issue.partner;
        double &value=lead==Edition::Voices ? issue.voices : issue.records;
        if (value>=Issue::needed) return false;
        value=std::min(value+dt,Issue::needed);
        if (value==Issue::needed && issue.missingLead()==usualBeat(i)) assignPartner();
        return true;
    }
};

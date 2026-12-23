# Race Planner

Planning and running a sim-racing team's endurance race: who drives when, and how the plan holds up once the race is underway.

## Language

**Race**:
One endurance event that a team plans together, stored on the server and reached through its **Share Link**.
_Avoid_: Race plan, event, session

**Share Link**:
The unguessable URL of a **Race**. Anyone who has it can view and edit that **Race**.
_Avoid_: Race Link, invite, password

**Remembered Races**:
The **Races** a particular browser has created or opened, kept so its user can find them again without the **Share Link**.
_Avoid_: My races, saved races, history

**Driver**:
A person on the team who may drive in a **Race**.
_Avoid_: Racer, member

**You**:
The **Driver** a browser has said it is. It is chosen, not proven: anyone with the **Share Link** can pick any **Driver**.
_Avoid_: Logged-in user, account, me

## Schedule

**Schedule**:
The **Stints** of a **Race** in order, each with its start, laps and **Planned End**, through to the flag, plus the fuel needed for the last one. Worked out from the **Race's** settings, **Drivers**, **Reference Laps** and what the team has entered on each **Stint**; never typed in.
_Avoid_: Race plan, plan, stint list

**Stint**:
One tank of fuel: the stretch of a **Race** between two pit stops, driven by one **Driver**. A driver's turn in the car is one or more consecutive **Stints**.
_Avoid_: Fuel stint, double stint (as a separate thing), shift

**Assign**:
To give a **Stint** to a **Driver**, making them the one who drives it. A **Stint** with no **Driver** is unassigned. Assigning never changes when a **Stint** happens.
_Avoid_: Reallocate, move, allocate

**Planned End**:
When a **Stint** is expected to finish, worked out from its start, its expected laps and pit time. Never typed in.
_Avoid_: Estimated end, ETA

**Actual End**:
When a **Stint** really finished (the moment the car rejoins the track after the stop), recorded by the team during the **Race**. Each **Stint** starts at the previous one's **Actual End** if recorded, otherwise its **Planned End**.
_Avoid_: Real end, finish time

**Fuel Mode**:
How hard a **Stint** is driven for fuel: standard or fuel-save. Fuel-save uses less fuel per lap but laps more slowly.
_Avoid_: Stint type, lap type, strategy

**In-Lap**:
The race lap on which a **Stint** ends with the car entering the pits, planned (ideal) or recorded (actual).
_Avoid_: Pit lap, box lap

**Fair Share**:
The minimum laps each **Driver** must complete: a quarter of the race laps divided by the number of **Drivers** who drive at least one **Stint**.
_Avoid_: Minimum drive time, quota

## Availability

**Availability**:
Whether a **Driver** can drive during a 30-minute slot of the **Race**: open, tentative, blocked, or not filled in.
_Avoid_: Schedule, rota, unassigned (that is a **Stint** with no **Driver**)

**Set Availability**:
To give a **Driver's** **Availability** one value (open, tentative, blocked, or cleared back to not filled in) over one half-hour or a run of them. Anyone with the **Share Link** can set any **Driver's** **Availability**.
_Avoid_: Paint, select, fill

**Availability Lanes**:
The view of a **Race** with one lane per **Driver** through its **Real Time**, where the team sets each **Driver's** **Availability**. On a desktop it can switch to **Edit Stints**; on a phone it only sets **Availability**.
_Avoid_: Grid, availability grid, planning grid

**Edit Stints**:
The way of using **Availability Lanes** in which the team gives **Stints** to **Drivers**. **Availability** is shown behind the **Stints** but can't be changed. Each person switches it on for themselves; it changes nothing for teammates.
_Avoid_: Stints tool, stint mode, assignment mode

## Time

**Real Time**:
Wall-clock time of the **Race**, independent of any **Driver's** location.
_Avoid_: GMT, server time

**Time of Day**:
The in-sim clock time, which differs from **Real Time** by a fixed offset set when the **Race** is configured.
_Avoid_: ToD, in-game time, sim time

**Local Time**:
**Real Time** shown in a **Driver's** own time zone.
_Avoid_: Driver time

**Session Start**:
The **Real Time** the **Race's** session opens in the sim, before racing begins.

**Green Flag**:
The **Real Time** racing starts. The first **Stint** starts here, and **Time of Day** is set from it.
_Avoid_: Race start, lights out

**Chequered Flag**:
The **Real Time** the **Race** ends: the **Green Flag** plus the race's length. "The flag" on its own means this one.
_Avoid_: Finish, race end

## Pace

**Time-of-Day Period**:
A named stretch of **Time of Day** (e.g. night, morning) with a factor saying how much faster or slower laps run in it than in other periods.
_Avoid_: ToD factor, track factor, time slot

**Reference Lap**:
A lap time a **Driver** has for a **Time-of-Day Period** and **Fuel Mode**: entered by the team, or a **Starting Guess**. A **Driver** may have at most one per period and **Fuel Mode**, and needs at least one standard one before driving a **Stint**.
_Avoid_: Benchmark, base lap, PB

**Starting Guess**:
A standard **Reference Lap** a **Driver** added on the Drivers page is given for each **Time-of-Day Period**: the median of the other **Drivers'** standard **Lap Times** then. Replaced by the first standard **Reference Lap** typed for them.

**Lap Time**:
How long a **Driver** is expected to take for one lap in a given **Time-of-Day Period** and **Fuel Mode**: their **Reference Lap** for that period and **Fuel Mode** if they have one, otherwise estimated from their nearest **Reference Lap** in the same **Fuel Mode** (the earlier one when two are equally near). A **Driver** with no fuel-save **Reference Laps** has fuel-save **Lap Times** estimated from their standard ones.
_Avoid_: Pace, driver factor, laptime

**Pace Adjustment**:
Extra time added to every lap from a given **Stint** onwards, for things like damage or tyre wear that slow the car for the rest of the **Race**.
_Avoid_: Pace modifier, penalty, offset

## Creating a Race

**Preset**:
A well-known sim event (e.g. Le Mans 24) a new **Race** can start from: its length, **Time Slots**, **Time-of-Day Periods** and rough **Car Class** figures. Kept in the repo as data; a **Race** copies what it needs, so changing a **Preset** never changes a **Race**.
_Avoid_: Template, event

**Time Slot**:
One of a **Preset's** start times: its **Session Start**, **Green Flag** and **Time of Day** at the **Green Flag**.
_Avoid_: Session, start time

**Car Class**:
A group of similar cars (GTP, LMP2, GT3) with rough tank size, fuel per lap, pit stop time and typical lap, used for a new **Race's** settings until the team measures its own.
_Avoid_: Car, category

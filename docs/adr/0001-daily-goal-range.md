# Daily goal is 1 to 16 focus rounds, default 8

The PRD (FR-10) gives the daily goal a default of 8 but no bounds. We
bound it to 1..16, enforced once in `SettingsRepository.saveDailyGoal` with
the numbers in `DailyGoal` (`lib/domain/models/daily_goal.dart`); a stored
value outside the range reads as the default.

The Clock face draws the goal as dots, 8 to a row, and two rows are the
most that stay legible on a phone-sized face. Sixteen 25-minute rounds,
more than six and a half hours of focus, is also past what a day of
Pomodoros sensibly holds, so a higher goal would only crowd the face. A
goal of 0 would show no dots and has no meaning as a goal, so 1 is the
floor.

## Considered options

- **No upper bound.** Rejected: the dots would wrap into rows that no
  longer fit the face, or shrink past legibility.

## Consequences

Raising the ceiling later means changing how the Clock face shows rounds
(for example a number past 16), not just the constant.

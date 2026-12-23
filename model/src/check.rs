//! A second look at every trace, written separately from the SystemVerilog assertions.
//! It only sees the frames in one trace, so it is a check on that trace and not a proof.

use crate::frame::{BLOCKS, Frame, Points, ROUTES, names};

const M1: u8 = 1 << 2;
const M2: u8 = 1 << 3;

/// Pairs of routes that can run side by side. Every other pair conflicts.
const COMPATIBLE: [(usize, usize); 4] = [(0, 2), (0, 4), (2, 3), (3, 4)];

/// The first rule each frame breaks, as (frame number, what went wrong).
pub fn problems(frames: &[Frame]) -> Vec<(usize, String)> {
    let mut found = Vec::new();
    for (n, f) in frames.iter().enumerate() {
        let busy = f.trains.iter().fold(0, |all, t| all | t);

        for a in 0..4 {
            for b in a + 1..4 {
                let both = f.trains[a] & f.trains[b];
                if both != 0 {
                    found.push((n, format!("P0: T{} and T{} are both on {}", a + 1, b + 1, names(both, &BLOCKS))));
                }
            }
        }
        for a in 0..6 {
            for b in a + 1..6 {
                let both_set = f.route_set >> a & 1 == 1 && f.route_set >> b & 1 == 1;
                if both_set && !COMPATIBLE.contains(&(a, b)) {
                    found.push((n, format!("P1: {} and {} are set together", ROUTES[a], ROUTES[b])));
                }
            }
        }
        if f.green != 0 && f.points == Points::Moving {
            found.push((n, "P2: a signal is green while the points are moving".into()));
        }
        // Blocks ahead of each signal, at NORMAL and at REVERSE. Bit order B2 B1 M2 M1 A2 A1.
        let paths = [(0b010100, 0b101100), (0b101000, 0b101000), (0b000101, 0b000101), (0b001010, 0b001101)];
        for (s, (straight, crossing)) in paths.into_iter().enumerate() {
            let path = if f.points == Points::Reverse { crossing } else { straight };
            if f.green >> s & 1 == 1 && busy & path != 0 {
                found.push((n, format!("P2: green into {}", names(busy & path, &BLOCKS))));
            }
        }
        if busy & (M1 | M2) != 0 && f.points == Points::Moving {
            found.push((n, "P3: the points are moving under a train".into()));
        }
        // Told to go somewhere else counts too: they will move in the next cycle.
        let told_to_move = f.points != Points::Moving && f.command_reverse != (f.points == Points::Reverse);
        if told_to_move && busy & (M1 | M2) != 0 {
            found.push((n, "P3: the points are told to move under a train".into()));
        }
        if told_to_move && f.green != 0 {
            found.push((n, "P2: a signal is green while the points are not where they should be".into()));
        }
        if n > 0 && frames[n - 1].reset && (f.green != 0 || f.route_set != 0) {
            found.push((n, "P4: not everything is red after reset".into()));
        }
    }
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    fn quiet() -> Frame {
        Frame { reset: false, request: 0, route_set: 0, green: 0, points: Points::Normal,
                command_reverse: false, trains: [0b000001, 0, 0b010000, 0], east: 0b0001 }
    }

    #[test]
    fn a_quiet_railway_has_no_problems() {
        assert!(problems(&[quiet(), quiet()]).is_empty());
    }

    #[test]
    fn each_rule_can_be_broken() {
        let cases = [
            ("P0", Frame { trains: [M1, 0, M1, 0], ..quiet() }),
            ("P1", Frame { route_set: 0b001001, ..quiet() }),
            ("P2", Frame { green: 0b0001, points: Points::Moving, ..quiet() }),
            ("P2", Frame { green: 0b0001, ..quiet() }), // BLK_B1 is occupied
            ("P3", Frame { trains: [M1, 0, 0, 0], points: Points::Moving, ..quiet() }),
        ];
        for (rule, frame) in cases {
            let found = problems(&[quiet(), frame]);
            assert!(found.iter().any(|(n, text)| *n == 1 && text.starts_with(rule)), "{rule}: {found:?}");
        }
        let after_reset = [Frame { reset: true, ..quiet() }, Frame { route_set: 1, ..quiet() }];
        assert!(problems(&after_reset)[0].1.starts_with("P4"));
    }
}

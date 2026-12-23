//! One frame is everything worth showing in one clock cycle.

use crate::vcd::Vcd;

pub const BLOCKS: [&str; 6] = ["BLK_A1", "BLK_A2", "BLK_M1", "BLK_M2", "BLK_B1", "BLK_B2"];
pub const SIGNALS: [&str; 4] = ["SIG_A1", "SIG_A2", "SIG_B1", "SIG_B2"];
pub const ROUTES: [&str; 6] =
    ["RT_A1_B1", "RT_A1_B2", "RT_A2_B2", "RT_B1_A1", "RT_B2_A2", "RT_B2_A1"];

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Points {
    Normal,
    Reverse,
    Moving,
}

#[derive(Clone, Debug)]
pub struct Frame {
    pub reset: bool,
    pub request: u8,   // one bit per route
    pub route_set: u8, // one bit per route
    pub green: u8,     // one bit per signal
    pub points: Points,
    pub command_reverse: bool,
    pub trains: [u8; 4], // for each train, one bit per block. 0 = no such train
    pub east: u8,        // one bit per train
}

/// Samples the waveform once per clock, just before each rising edge.
/// Cycle 0 is dropped: the registers have no known value until the first reset.
pub fn frames(vcd: &Vcd) -> Result<Vec<Frame>, String> {
    let mut times = vcd.rising("clk")?;
    if !times.contains(&vcd.end) {
        times.push(vcd.end + 1);
    }
    let mut frames = Vec::new();
    for time in times {
        let get = |name: &str| vcd.before(name, time);
        if get("started")? == 0 {
            continue;
        }
        let on = get("on")?;
        frames.push(Frame {
            reset: get("rst")? == 1,
            request: get("request")? as u8,
            route_set: get("route_set")? as u8,
            green: get("signal_green")? as u8,
            points: match (get("pt_normal")?, get("pt_reverse")?) {
                (1, 0) => Points::Normal,
                (0, 1) => Points::Reverse,
                (0, 0) => Points::Moving,
                _ => return Err("points read NORMAL and REVERSE at once".into()),
            },
            command_reverse: get("pt_cmd_reverse")? == 1,
            // Four trains of six bits each, packed into one number.
            trains: [0, 1, 2, 3].map(|i| (on >> (6 * i) & 0x3f) as u8),
            east: get("east")? as u8,
        });
    }
    Ok(frames)
}

/// The names whose bits are set, joined up: names(0b101, &ROUTES) -> "RT_A1_B1 RT_A2_B2"
pub fn names(bits: u8, all: &[&str]) -> String {
    let set: Vec<&str> =
        all.iter().enumerate().filter(|(i, _)| bits >> i & 1 == 1).map(|(_, name)| *name).collect();
    if set.is_empty() { "-".into() } else { set.join(" ") }
}

/// A table that can be read without a waveform viewer.
pub fn text_table(frames: &[Frame]) -> String {
    let mut out = format!(
        "{:>5}  {:<3}  {:<26} {:<18} {:<14} {:<7} {}\n",
        "cycle", "rst", "routes set", "green", "PT_M", "command", "trains"
    );
    for (cycle, f) in frames.iter().enumerate() {
        let trains: Vec<String> = (0..4)
            .filter(|&i| f.trains[i] != 0)
            .map(|i| {
                let way = if f.east >> i & 1 == 1 { "east" } else { "west" };
                format!("T{} {way} on {}", i + 1, names(f.trains[i], &BLOCKS))
            })
            .collect();
        let line = format!(
            "{:>5}  {:<3}  {:<26} {:<18} {:<14} {:<7} {}",
            cycle + 1,
            if f.reset { "yes" } else { "" },
            names(f.route_set, &ROUTES),
            names(f.green, &SIGNALS),
            format!("{:?}", f.points).to_uppercase(),
            if f.command_reverse { "REVERSE" } else { "NORMAL" },
            trains.join(", ")
        );
        out.push_str(line.trim_end());
        out.push('\n');
    }
    out
}

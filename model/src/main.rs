//! Usage: traces <list.txt> <folder with .vcd files> <project folder>
//!
//! For each line in the list, reads <name>.vcd and checks it again. Then writes:
//!   ui/traces.js                    every trace, for the page to replay
//!   ui/results.js                   the proof results, copied from formal/results/summary.txt
//!   formal/results/<name>.txt       a readable table for each counterexample
//!
//! It stops with an error if a good trace breaks a rule or a bug trace does not.

use std::{env, fs, process::exit};
use traces::frame::{Frame, Points, frames, text_table};
use traces::{check, vcd::Vcd};

fn main() {
    // `?` cannot be used in main without a return type, so the work is in run().
    if let Err(message) = run() {
        eprintln!("error: {message}");
        exit(1);
    }
}

fn run() -> Result<(), String> {
    let args: Vec<String> = env::args().collect();
    let [_, list, vcd_folder, project] = args.as_slice() else {
        return Err("usage: traces <list.txt> <vcd folder> <project folder>".into());
    };
    let read = |path: &str| fs::read_to_string(path).map_err(|e| format!("{path}: {e}"));
    let write = |path: &str, text: &str| fs::write(path, text).map_err(|e| format!("{path}: {e}"));

    let mut js = String::from("// Made by model/ from real waveforms. Do not edit.\nconst TRACES = [\n");
    for line in read(list)?.lines().filter(|l| !l.is_empty() && !l.starts_with('#')) {
        // name | module | rule it must break, or "none" | title | description
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        let [name, module, breaks, title, about] = cells.as_slice() else {
            return Err(format!("bad line in list: {line}"));
        };
        let vcd = Vcd::parse(&read(&format!("{vcd_folder}/{name}.vcd"))?, module)?;
        let frames = frames(&vcd)?;
        let problems = check::problems(&frames);

        let mut problem_at = 0;
        let mut diff = String::new();
        let problem = if *breaks == "none" {
            if let Some((n, text)) = problems.first() {
                return Err(format!("{name}: cycle {}: {text}", n + 1));
            }
            String::new()
        } else {
            let (n, text) = problems
                .iter()
                .find(|(_, text)| text.starts_with(breaks))
                .ok_or(format!("{name}: expected {breaks} to be broken, but it is not"))?;
            problem_at = n + 1;
            // bug1_p0 -> formal/bugs/bug1.patch. Keep only the changed lines.
            let bug = name.split('_').next().unwrap();
            diff = read(&format!("{project}/formal/bugs/{bug}.patch"))?
                .lines()
                .filter(|l| l.starts_with(['+', '-']) && !l.starts_with("+++") && !l.starts_with("---"))
                // Squeeze runs of spaces so the change fits on the page.
                .map(|l| l.split_whitespace().collect::<Vec<_>>().join(" "))
                .collect::<Vec<_>>()
                .join("\n");
            let header = format!("{title}\n{about}\n\nCycle {}: {text}\n\n", n + 1);
            write(&format!("{project}/formal/results/{name}.txt"), &(header + &text_table(&frames)))?;
            text.clone()
        };
        println!("{name}: {} cycles, {}", frames.len(), if problem.is_empty() { "no rule broken" } else { &problem });

        js += &format!(
            "{{ id: {name:?}, title: {title:?}, about: {about:?}, problem: {problem:?}, problemAt: {problem_at}, diff: {diff:?}, frames: [\n"
        );
        for f in &frames {
            js += &js_frame(f);
        }
        js += "] },\n";
    }
    js += "];\n";
    write(&format!("{project}/ui/traces.js"), &js)?;

    let mut results = String::from("// Copied from formal/results/summary.txt by model/. Do not edit.\nconst RESULTS = [\n");
    for line in read(&format!("{project}/formal/results/summary.txt"))?.lines() {
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        if let [task, status, detail] = cells.as_slice() {
            results += &format!("{{ task: {task:?}, status: {status:?}, detail: {detail:?} }},\n");
        }
    }
    results += "];\n";
    write(&format!("{project}/ui/results.js"), &results)
}

/// [reset, request, route_set, green, points, command, [trains], east]
fn js_frame(f: &Frame) -> String {
    let points = match f.points {
        Points::Normal => 0,
        Points::Reverse => 1,
        Points::Moving => 2,
    };
    format!(
        "[{},{},{},{},{points},{},{:?},{}],\n",
        u8::from(f.reset), f.request, f.route_set, f.green, u8::from(f.command_reverse), f.trains, f.east
    )
}

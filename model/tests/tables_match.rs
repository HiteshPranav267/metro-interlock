//! The tables exist in three places: docs/layout.md for people, ui/layout.js for the page and
//! rtl/interlock_pkg.sv for the hardware. This test fails if they ever disagree.

use std::fs;
use traces::frame::{BLOCKS, ROUTES};

fn read(path: &str) -> String {
    fs::read_to_string(format!("{}/../{path}", env!("CARGO_MANIFEST_DIR"))).unwrap()
}

/// Rows of every Markdown table, split into trimmed cells.
fn rows(markdown: &str) -> Vec<Vec<String>> {
    markdown
        .lines()
        .filter(|line| line.starts_with('|'))
        .map(|line| line.trim_matches('|').split('|').map(|c| c.trim().replace("**", "")).collect())
        .collect()
}

/// The 6'b... rows of one table in the package. They are listed from route 5 down to 0.
fn table(package: &str, name: &str) -> Vec<u32> {
    let start = package.find(&format!("{name} = {{")).expect(name);
    let body = &package[start..start + package[start..].find("};").unwrap()];
    let mut values: Vec<u32> =
        body.split("\n    6'b").skip(1).map(|s| u32::from_str_radix(&s[..6], 2).unwrap()).collect();
    values.reverse();
    values
}

fn mask(list: &str) -> u32 {
    list.split(", ").map(|b| 1 << BLOCKS.iter().position(|x| *x == b).expect(b)).sum()
}

#[test]
fn routes_agree() {
    let (docs, page, package) =
        (rows(&read("docs/layout.md")), read("ui/layout.js"), read("rtl/interlock_pkg.sv"));
    let blocks = table(&package, "ROUTE_BLOCKS");
    let starts = table(&package, "ROUTE_START");
    let ends = table(&package, "ROUTE_END");
    let reverse = package.split("ROUTE_REVERSE = 6'b").nth(1).unwrap();
    let reverse = u32::from_str_radix(&reverse[..6], 2).unwrap();
    let by_signal = table(&package, "SIGNAL_ROUTES");

    for (r, route) in ROUTES.iter().enumerate() {
        assert!(package.contains(&format!("{route} = {r};")), "{route} has a different number");
        let row = docs.iter().find(|row| row[0] == *route && row.len() == 4).expect(route);
        let (signal, needs, points) = (&row[1], &row[2], &row[3]);
        let start = signal.replace("SIG", "BLK");
        let last = needs.rsplit(", ").next().unwrap();

        assert_eq!(blocks[r], mask(needs), "{route} blocks");
        assert_eq!(starts[r], mask(&start), "{route} start");
        assert_eq!(ends[r], mask(last), "{route} end");
        assert_eq!(reverse >> r & 1 == 1, points == "REVERSE", "{route} points");
        let s = ["SIG_A1", "SIG_A2", "SIG_B1", "SIG_B2"].iter().position(|x| x == signal).unwrap();
        for (other, routes) in by_signal.iter().enumerate() {
            assert_eq!(routes >> r & 1 == 1, other == s, "{route} signal");
        }

        let quoted = needs.replace(", ", "\", \"");
        let line = format!(
            "{{ id: \"{route}\", from: \"{start}\", signal: \"{signal}\", blocks: [\"{quoted}\"], points: \"{points}\" }}"
        );
        assert!(page.contains(&line), "ui/layout.js does not contain {line}");
    }
}

#[test]
fn conflicts_agree() {
    let (docs, page) = (rows(&read("docs/layout.md")), read("ui/layout.js"));
    let conflicts = table(&read("rtl/interlock_pkg.sv"), "ROUTE_CONFLICTS");
    for (a, route) in ROUTES.iter().enumerate() {
        let row = docs.iter().find(|row| row[0] == *route && row.len() == 7).expect(route);
        for (b, other) in ROUTES.iter().enumerate() {
            let cell = conflicts[a] >> b & 1 == 1;
            let expected = if a == b { "-" } else if cell { "X" } else { "ok" };
            assert_eq!(row[b + 1], expected, "docs: {route} with {other}");
            if a < b {
                let line = format!("{{ a: \"{route}\", b: \"{other}\", conflict: {cell},");
                assert!(page.contains(&line), "ui/layout.js does not contain {line}");
            }
        }
    }
}

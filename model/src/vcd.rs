//! A very small reader for VCD, the plain-text waveform format.
//!
//! The header gives every signal a short code:   $var wire 6 K occupied [5:0] $end
//! After it come times and changes:              #35   b000101 K   1H

use std::collections::HashMap;

pub struct Vcd {
    /// signal name -> its code in the file
    codes: HashMap<String, String>,
    /// code -> every change, as (time, value)
    changes: HashMap<String, Vec<(u64, u64)>>,
    pub end: u64,
}

impl Vcd {
    /// Reads the signals of one module and skips everything inside or around it.
    pub fn parse(text: &str, module: &str) -> Result<Vcd, String> {
        let mut codes = HashMap::new();
        let mut changes: HashMap<String, Vec<(u64, u64)>> = HashMap::new();
        let mut scope: Vec<&str> = Vec::new();
        let mut now = 0;

        for line in text.lines() {
            let words: Vec<&str> = line.split_whitespace().collect();
            // Matching on a slice is like a switch that can also look inside the array.
            match words.as_slice() {
                ["$scope", _, name, ..] => scope.push(name),
                ["$upscope", ..] => {
                    scope.pop();
                }
                ["$var", _, _, code, name, ..] if scope.last() == Some(&module) => {
                    codes.insert(name.to_string(), code.to_string());
                }
                [time] if time.starts_with('#') => {
                    now = time[1..].parse().map_err(|_| format!("bad time: {line}"))?;
                }
                [value, code] if value.starts_with('b') => {
                    // x means unknown. Read it as 0. Only cycle 0 has any.
                    let bits = value[1..].replace(['x', 'z'], "0");
                    let number = u64::from_str_radix(&bits, 2);
                    // Wide signals that do not fit in 64 bits are not ones we use.
                    if let Ok(number) = number {
                        changes.entry(code.to_string()).or_default().push((now, number));
                    }
                }
                [one] if one.starts_with(['0', '1', 'x', 'z']) => {
                    let bit = u64::from(one.starts_with('1'));
                    changes.entry(one[1..].to_string()).or_default().push((now, bit));
                }
                _ => {}
            }
        }
        if codes.is_empty() {
            return Err(format!("no signals found in module {module}"));
        }
        Ok(Vcd { codes, changes, end: now })
    }

    fn changes(&self, name: &str) -> Result<&[(u64, u64)], String> {
        let code = self.codes.get(name).ok_or(format!("no signal called {name}"))?;
        // A signal that never changes may have no entry at all.
        Ok(self.changes.get(code).map_or(&[], |list| list.as_slice()))
    }

    /// The value of a signal just before `time`.
    pub fn before(&self, name: &str, time: u64) -> Result<u64, String> {
        let list = self.changes(name)?;
        let count = list.partition_point(|&(t, _)| t < time);
        Ok(if count == 0 { 0 } else { list[count - 1].1 })
    }

    /// Every time a one-bit signal goes from 0 to 1.
    pub fn rising(&self, name: &str) -> Result<Vec<u64>, String> {
        let mut last = 0;
        let mut times = Vec::new();
        for &(time, value) in self.changes(name)? {
            if last == 0 && value == 1 {
                times.push(time);
            }
            last = value;
        }
        Ok(times)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const SMALL: &str = "$scope module top $end\n$var wire 1 ! clk $end\n$var wire 4 A bus [3:0] $end\n\
        $scope module inner $end\n$var wire 4 B bus [3:0] $end\n$upscope $end\n$upscope $end\n\
        #0\n0!\nb0011 A\nb1111 B\n#5\n1!\nb0100 A\n#10\n0!\n#15\n1!\n";

    #[test]
    fn reads_the_value_just_before_a_clock_edge() {
        let vcd = Vcd::parse(SMALL, "top").unwrap();
        assert_eq!(vcd.rising("clk").unwrap(), [5, 15]);
        assert_eq!(vcd.before("bus", 5).unwrap(), 3); // old value, as a flip-flop would see it
        assert_eq!(vcd.before("bus", 15).unwrap(), 4);
    }

    #[test]
    fn missing_things_are_errors() {
        assert!(Vcd::parse(SMALL, "nothing").is_err());
        assert!(Vcd::parse(SMALL, "top").unwrap().before("ghost", 5).is_err());
    }
}

//! Turns waveforms from the simulator and the solver into something people can read.
//!
//! waveform (.vcd) -> frames, one per clock cycle -> a second check -> text table or web page data

pub mod check;
pub mod frame;
pub mod vcd;

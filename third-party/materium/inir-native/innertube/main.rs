mod innertube;
mod net;
mod pyrt;
mod region {
    pub mod script;
}
mod ytmusic_auth;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    std::process::exit(innertube::run_cli(&args));
}

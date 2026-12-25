use futures::executor::block_on;
use par::Session;
use par::exchange::{Recv, Send};

// A conversation as a type: first a question comes in, then an answer goes out.
type Guest = Recv<String, Send<String>>;

async fn talk(guest: Guest) {
    let (question, guest) = guest.recv().await;
    guest.send1(format!("{question}? Yes."));
}

fn main() {
    let host = <Guest as Session>::Dual::fork_sync(|guest| {
        std::thread::spawn(|| block_on(talk(guest)));
    });
    println!("{}", block_on(host.send("Cake".into()).recv1()));
}

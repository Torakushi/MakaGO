use reqwest::{StatusCode, blocking::Client};
use std::{
    sync::Mutex,
    time::{Duration, Instant},
};

const MAX_RETRIES: u32 = 5;

// OGS caps around 1 req/s, faster gets 429
const REQUEST_GAP: Duration = Duration::from_millis(1001);

// one client for everything, with a timeout
pub fn build_client() -> reqwest::Result<Client> {
    let user_agent = format!(
        "MakaGO-{}/{}",
        env!("CARGO_PKG_NAME"),
        env!("CARGO_PKG_VERSION")
    );
    Client::builder()
        .user_agent(user_agent)
        .timeout(Duration::from_secs(30))
        .build()
}

// exponential backoff, capped at 60s
fn backoff(attempt: u32) -> Duration {
    Duration::from_secs(2u64.pow(attempt).min(60))
}

// shared clock: all workers together do 1 req per gap, not 1 each.
// workers only hide network lag, the gap caps the rate.
// Might be seen as overkill, but it was a nice exercise for me :)
fn throttle(limiter: &Mutex<Instant>) {
    let start = {
        let mut slot = limiter.lock().unwrap();
        let now = Instant::now();
        let start = now.max(*slot);
        *slot = start + REQUEST_GAP;
        start
    };

    let now = Instant::now();
    if start > now {
        std::thread::sleep(start - now)
    }
}

// pause before each call, retry on 429/5xx, give up after MAX_RETRIES
pub fn polite_fetch(
    limiter: &Mutex<Instant>,
    client: &Client,
    url: &str,
) -> Result<String, Box<dyn std::error::Error>> {
    // let's be polite!
    throttle(limiter);
    for attempt in 0..MAX_RETRIES {
        let resp = client.get(url).send()?;
        let status = resp.status();
        if status.is_success() {
            return Ok(resp.text()?);
        }

        if status == StatusCode::TOO_MANY_REQUESTS {
            let retry_after = resp.headers().get(reqwest::header::RETRY_AFTER);

            let wait = retry_after
                .and_then(|v| v.to_str().ok())
                .and_then(|s| s.parse::<u64>().ok())
                .map(Duration::from_secs)
                .unwrap_or_else(|| backoff(attempt));

            if attempt + 1 < MAX_RETRIES {
                eprintln!(
                    "{status} on {url}, retry {}/{MAX_RETRIES} in {wait:?}",
                    attempt + 1
                );
                std::thread::sleep(wait);
            }
            continue;
        }

        if status.is_server_error() {
            let wait = backoff(attempt);
            if attempt + 1 < MAX_RETRIES {
                eprintln!(
                    "{status} on {url}, retry {}/{MAX_RETRIES} in {wait:?}",
                    attempt + 1
                );
                std::thread::sleep(wait);
            }
            continue;
        }

        return Err(format!("status {status} for {url}").into());
    }

    Err(format!("gave up after {MAX_RETRIES} tries on {url}").into())
}

#[cfg(test)]
mod tests {

    use httpmock::{Method::GET, MockServer};

    use super::*;

    #[test]
    fn backoff_grows_then_cap() {
        assert_eq!(backoff(0), Duration::from_secs(1));
        assert_eq!(backoff(1), Duration::from_secs(2));
        assert_eq!(backoff(10), Duration::from_secs(60));
    }

    #[test]
    fn body_on_200() {
        let server = MockServer::start();
        let m = server.mock(|when, then| {
            when.method(GET).path("/p");
            then.status(200).body("yo");
        });
        let client = build_client().unwrap();
        let limiter = Mutex::new(Instant::now());

        let resp = polite_fetch(&limiter, &client, &server.url("/p"));

        assert!(resp.is_ok());
        assert_eq!(resp.unwrap(), "yo");
        assert_eq!(m.calls(), 1);
    }

    #[test]
    fn user_agent_injection() {
        let server = MockServer::start();
        let ua = format!(
            "MakaGO-{}/{}",
            env!("CARGO_PKG_NAME"),
            env!("CARGO_PKG_VERSION")
        );
        let m = server.mock(|when, then| {
            when.method(GET).path("/p").header("user-agent", &ua); // le when MATCHE l'en-tête
            then.status(200).body("ok");
        });
        let client = build_client().unwrap();
        let limiter = Mutex::new(Instant::now());

        let resp = polite_fetch(&limiter, &client, &server.url("/p"));

        assert!(resp.is_ok());
        assert_eq!(resp.unwrap(), "ok");
        assert_eq!(m.calls(), 1);
    }

    #[test]
    fn gives_up_after_retries_on_429() {
        let server = MockServer::start();
        let m = server.mock(|when, then| {
            when.method(GET).path("/p");
            then.status(429).header("Retry-After", "0");
        });
        let client = build_client().unwrap();
        let limiter = Mutex::new(Instant::now());

        let resp = polite_fetch(&limiter, &client, &server.url("/p"));

        assert!(resp.is_err());
        assert!(resp.unwrap_err().to_string().contains("gave up"));
        assert_eq!(m.calls(), MAX_RETRIES as usize);
    }

    #[test]
    fn no_retry_on_404() {
        let server = MockServer::start();
        let m = server.mock(|when, then| {
            when.method(GET).path("/p");
            then.status(404);
        });
        let client = build_client().unwrap();
        let limiter = Mutex::new(Instant::now());

        let resp = polite_fetch(&limiter, &client, &server.url("/p"));
        assert!(resp.is_err());
        assert_eq!(m.calls(), 1);
    }
}

use s3_core::rt::{Out, Program, Rt, Status};
use std::sync::{Arc, Mutex};

fn run(src: &str) -> String {
    static P: Program = Program::with_lib(s3_core::LIB);
    let output = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&P, Out::Buf(output.clone()));
    if let Status::Error(e) = rt.run_text(src) {
        panic!("{e}")
    }
    rt.flush();
    let bytes = output.lock().unwrap().clone();
    String::from_utf8(bytes).unwrap()
}

#[test]
fn strict_json_and_pointer_edges() {
    let parse = s3_core::json::J::strict;
    for bad in [
        "01",
        "-01",
        ".2",
        "2.",
        "1e+",
        "+1",
        "1e999",
        "\"\t\"",
        r#""\uD800\u0061""#,
        r#""\uDE00""#,
    ] {
        assert!(parse(bad).is_err(), "{bad}");
    }
    assert_eq!(parse(r#""\uD83D\uDE00""#).unwrap().str(), Some("😀"));
    assert_eq!(parse("-1.2E+2").unwrap().num(), Some(-120.));
    assert_eq!(run(r#"
        '{"x":1,"x":2,"a":3}' {} v json_get  v~ >
        '[0]' /01 v json_get  v~ >!
        '[0]' /9 v json_get  v~ >!
        '{}' '/~9' v json_get  v~ >!
        '{}' /a/b 4 v json_set  v~ >!
        '[0]' /0 false v json_set  v~ >?
        'null' {} '[1]' v json_set  v~ >?
    "#), "\n {\"a\":3,\"x\":2}\n invalid index\n missing\n invalid pointer\n missing\n [false]\n [1]");
}

#[test]
fn packet_boundaries_and_errors() {
    let payload = "00ff0123".repeat(2048);
    let src = r#"
        127.0.0.1:0 sock addr udp_bind
        sock addr~ {PAYLOAD} count udp_send count~ >
        sock 1000 pkt udp_recv
        pkt~ /hex answer json_text answer~ >
        sock addr~ 0 status udp_send status~ >!
        sock 0 status udp_recv status~ >!
        sock status udp_close
        sock 50 status udp_recv status~ >!
        ff status from_hex status~ >!
    "#
    .replace("PAYLOAD", &payload);
    assert_eq!(run(&src), format!("\n 8192\n {payload}\n invalid hex\n expected positive timeout in ms\n unknown socket\n invalid UTF-8"));
}

#[test]
fn transactions_conflicts_and_format_guard() {
    let dir = std::env::temp_dir().join(format!(
        "s3-test-data-{}-{}",
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    ));
    std::fs::create_dir(&dir).unwrap();
    let path = dir.join("test.s3db");
    let execute = |s: &str| run(&s.replace("PATH", &path.to_string_lossy()));
    assert_eq!(
        execute(
            r#"
        'PATH' one ok db_open
        'PATH' two ok db_open
        one ok db_begin
        one empty {} ok db_put
        one literal {404} ok db_put
        one literal got db_get  got~ >?
        one ok db_rollback
        one literal got db_get  got~ >!
        one ok db_begin
        one empty {} ok db_put
        one literal {404} ok db_put
        one ok db_commit
        two stale bad msg db_put  msg~ >!
        one ok db_begin
        one literal ok db_del
        one ok db_close
    "#
        ),
        "\n 404\n missing\n store changed"
    );
    assert_eq!(
        execute(
            r#"
        'PATH' db ok db_open
        db literal got db_get  yes? no! got~ >
        db empty got db_get  yes? no! {<~got~>} >
        db empty ok db_del
        db keysout db_keys keysout~ >
    "#
        ),
        "\n yes 404\n yes <>\n [\"literal\"]"
    );
    let original = std::fs::read(&path).unwrap();
    std::fs::write(dir.join("test.s3db.pending"), "busy").unwrap();
    assert_eq!(
        execute("'PATH' db ok db_open db x y msg db_put msg~ >!"),
        "\n store busy"
    );
    assert_eq!(std::fs::read(&path).unwrap(), original);
    std::fs::write(&path, "other-format").unwrap();
    assert_eq!(
        execute("'PATH' db msg db_open msg~ >!"),
        "\n unknown store format"
    );
    assert_eq!(std::fs::read(&path).unwrap(), b"other-format");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn low_latency_tcp_preserves_peer_and_error_scripts() {
    let src = r#"
        127.0.0.1:0 server s tcp
        {127.0.0.1:~port~} client cn tcp
        server conn an tcp
        {~peer~} {} != {peer present} >?
        client ping f_ conn request _f request~ >
        conn pong f_ client reply _f reply~ >
        conn f- client f- server f-
        server gone an {{closed listener} >} tcp
    "#;
    assert_eq!(run(src), "\n peer present\n ping\n pong\n closed listener");
}

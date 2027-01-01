use std::{
    fs,
    path::PathBuf,
    process::{Command, Output},
};

fn sandbox(name: &str) -> PathBuf {
    let p =
        PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(format!("{name}-{}", std::process::id()));
    fs::create_dir_all(&p).unwrap();
    p
}

fn run(dir: &PathBuf, args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(dir)
        .args(args)
        .output()
        .unwrap()
}

#[test]
fn unresolved_text_never_replaces_a_binary() {
    let dir = sandbox("closed");
    fs::write(dir.join("open.s"), "args 0 input [l] input~ ~").unwrap();
    fs::write(dir.join("out"), "previous").unwrap();
    let result = run(&dir, &["standalone", "open.s", "-o", "out"]);
    assert!(!result.status.success());
    assert!(String::from_utf8_lossy(&result.stderr).contains("finite set"));
    assert_eq!(fs::read(dir.join("out")).unwrap(), b"previous");
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn standalone_matches_the_machine() {
    let dir = sandbox("elf");
    let compare = |src: &str, counts: &[usize]| {
        fs::write(dir.join("main.s"), src).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(
            built.status.success(),
            "{src}\n{}",
            String::from_utf8_lossy(&built.stderr)
        );
        let image = fs::read(dir.join("image")).unwrap();
        assert_eq!(&image[..4], b"\x7fELF");
        assert_eq!(&image[56..58], &[1, 0]); // one program header
        assert_eq!(&image[64..72], &[1, 0, 0, 0, 5, 0, 0, 0]); // PT_LOAD RX
        for &n in counts {
            let args = vec!["x"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let got = Command::new(dir.join("image"))
                .args(&args)
                .output()
                .unwrap();
            assert!(expected.status.code().is_some());
            assert_eq!(
                (got.status.code(), got.stdout),
                (expected.status.code(), expected.stdout),
                "{src} with {n} arguments"
            );
        }
        image
    };
    let walk = include_str!("../../examples/byte-walk.s");
    let image = compare(walk, &[0]);
    // Change only the embedded final byte. Both matches must be computed
    // by the image itself and the two calls must share the same input.
    let mut patched = image.clone();
    let locations: Vec<_> = image
        .windows(5)
        .enumerate()
        .filter_map(|(i, w)| (w == b"ababa").then_some(i))
        .collect();
    assert_eq!(locations.len(), 1);
    patched[locations[0] + 4] = b'x';
    fs::write(dir.join("image"), patched).unwrap();
    let got = Command::new(dir.join("image")).output().unwrap();
    assert!(got.status.success());
    assert_eq!(got.stdout, b"\n 3 3\n 5 0");
    for (hex, start) in [
        ("{}", "0 pos# 0 state#"),
        ("616261", "3 pos# 3 state#"),
        ("616261", "1 pos# 1 state#"),
        ("6162ff", "0 pos# 0 state#"),
        ("ffffffffffffffffffffff616261", "0 pos# 0 state#"),
    ] {
        compare(
            &walk
                .replace("6162616261", hex)
                .replace("0 pos# 0 state#", start),
            &[0],
        );
    }
    compare(
        &walk
            .replace("61 62 61 {}", "6161 62 61 {}")
            .replace("0 1 2 3 bases", "0 2 3 4 bases")
            .replace("1 2 3 edges", "1 0 2 3 edges"),
        &[0],
    );
    // Row strides cover each LEA encoding and the general multiply.
    for symbols in [1, 3, 4, 8] {
        let labels = &"6162636465666768"[..symbols * 2];
        let edges = "1 ".repeat(symbols);
        let src = format!(
            r"{labels} 61 labels \l
            0 {symbols} bases \l
            {edges}0 edges \l
            0 0 failure \l
            0 0 stops \l
            616161 0 0 labels bases edges failure stops pos state \byte_walk
            pos~ state~ >"
        );
        compare(&src, &[0]);
    }
    for bad in [
        walk.replace("6162616261", "616261zz"),
        walk.replace("0 pos#", "6 pos#"),
        walk.replace("0 state#", "4 state#"),
        walk.replace("0 0 0 1 failure", "0 2 1 1 failure"),
        walk.replace("1 2 3 edges", "1 2 4 edges"),
        walk.replace("pos state \\byte_walk", "pos pos \\byte_walk"),
    ] {
        fs::write(dir.join("main.s"), bad).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(!built.status.success());
        assert!(String::from_utf8_lossy(&built.stderr).contains("byte_walk"));
    }
    let small = compare(
        include_str!("../../examples/standalone.s"),
        &[0, 1, 2, 3, 255, 256, 257],
    );
    assert!(small.len() <= 153);
    compare(include_str!("../../tools/llvm/correlated.s"), &[0, 1, 2]);
    for k in [0, 1, 2, 3, 5, 9, 7, 255, 300] {
        compare(
            &format!("argc~ 256 % =~ {k} * =~ 17 - =~ <--"),
            &[0, 7, 255, 256],
        );
    }
    let msg = "é".repeat(140);
    for cmp in ["==", "<<", ">>", "<<=", ">>="] {
        compare(
            &format!("{{{{{msg}}} >}} printit$ argc~ 128 {cmp} printit.? //"),
            &[127, 128, 129],
        );
    }
    // Runtime extent, empty join, boundaries on both sides of a flush,
    // and at least two writes. Unrolling would lose the shared loop.
    let pipeline = include_str!("../../examples/standalone-loop.s");
    let fused = compare(pipeline, &[0, 1, 4, 127, 128, 129, 256, 257]);
    assert!(fused
        .windows(5)
        .any(|x| x == [0x48, 0x8d, 0x44, 0x00, 0xfe]));
    let one = "{n~ xs l} fill$ argc~ fill &&&\n⟪xs…⟫ 2 * =~ 2 - =~ ⨝ ys into\nys o l/ {~o~} >";
    assert_eq!(fused, compare(one, &[0, 8]));
    for (scale, offset) in [(2, -128), (3, 127), (5, 128), (9, -129), (-7, 42)] {
        compare(
            &one.replace("2 * =~ 2 -", &format!("{scale} * =~ {offset} +")),
            &[1, 8],
        );
    }
    // The first 256 indices can be unrolled in the PE. They must be
    // checked before recognizing the residual recursive fill.
    let fixed = compare(&one.replace("argc~ fill", "1024 fill"), &[0]);
    assert_eq!(fixed.len(), fused.len() + 3);
    compare(
        include_str!("../../tools/llvm/lane-correlated.s"),
        &[0, 1, 2],
    );
    compare(
        "-2147483648 0 2147483647 xs l\n⟪xs…⟫ 1000000 * =~ argc~ + =~ ⨝ ys into\nys o l/ {~o~} >",
        &[0, 3],
    );
    // Existing short, fully folded fractional programs remain valid.
    compare("1 2 3 xs l\n⟪xs…⟫ 2 / =~ ⨝ ys into\nys o l/ {~o~} >", &[0]);
    let sum = include_str!("../../examples/standalone-sum.s");
    let square = compare(sum, &[0, 1, 2, 17, 257]);
    let snapshot = compare(include_str!("../../examples/standalone-snapshot.s"), &[0, 1, 7, 129]);
    assert_eq!(snapshot, square, "copy followed by dropping the source should emit no extra code");
    // Sum of odd numbers. mov rax,r13 / imul rax,r13 without a loop.
    assert_eq!(
        &square[133..140],
        &[0x4c, 0x89, 0xe8, 0x49, 0x0f, 0xaf, 0xc5]
    );
    for (k, b) in [(-6, 5), (4, -3), (10, 1), (0, 7)] {
        compare(
            &sum.replace("2 * =~ 1 +", &format!("{k} * =~ {b} +")),
            &[0, 1, 3, 127],
        );
    }
    let signed = sum.replace("2 * =~ 1 +", "-3 * =~ 7 +");
    for word in ["lsum", "lmin", "lmax"] {
        compare(&signed.replace("lsum", word), &[0, 1, 2, 9, 129]);
    }
    compare(&sum.replace("2 * =~ 1 +", "argc~ + =~ 5 -"), &[0, 1, 6]);
    compare(&signed.replace("argc~ fill", "513 fill"), &[0]);
    // A runtime coefficient keeps the irregular list live after specialization.
    let literal = sum
        .replace("{n~ xs l} fill$ argc~ fill &&&", "-3 5 xs l")
        .replace("2 *", "argc~ *");
    for word in ["lsum", "lproduct", "lmin", "lmax"] {
        compare(&literal.replace("lsum", word), &[0, 1, 7, 128]);
    }
    compare(
        &sum.replace("2 * =~ 1 +", "0 * =~ 1 -")
            .replace("lsum", "lproduct"),
        &[0, 1, 2, 129],
    );
    let score = include_str!("../../examples/standalone-score.s");
    let image = compare(score, &[0, 1, 2, 9, 128]);
    // LEA rax,[rax+rax*2-7] immediately follows the square.
    assert_eq!(&image[140..145], &[0x48, 0x8d, 0x44, 0x40, 0xf9]);
    assert_eq!(image, compare(&score.replace("7 -", "3 - =~ 4 -"), &[0, 5]));
    assert_eq!(
        square,
        compare(&sum.replace("lsum", "lsum 1 + =~ 1 - =~"), &[0, 7])
    );
    for word in ["lsum", "lproduct", "lmin", "lmax"] {
        compare(
            &literal.replace("lsum", &format!("{word} 2 * =~ argc~ + =~ 9 - =~")),
            &[0, 1, 7],
        );
    }
    compare(&signed.replace("lsum", "lsum 3 * =~ 7 - =~"), &[0, 2, 9]);
    let choice = include_str!("../../examples/standalone-choice.s");
    let float = include_str!("../../examples/standalone-float-guard.s");
    let fp = compare(float, &[0, 1, 2, 3, 4, 5, 257]);
    assert!(fp.windows(4).any(|b| b == [0xf2, 0x0f, 0x5e, 0xc1]));
    for predicate in ["==", "<<", ">>", "<<=", ">>="] {
        for guard in [
            "score~ 2.1 OP",
            "score~ 3 / =~ 0.6666666666666666 OP",
            "score~ -20 / =~ ratio# -0.1 ratio~ OP",
        ] {
            compare(
                &choice.replace("score~ 2 >>=", &guard.replace("OP", predicate)),
                &[0, 2, 3, 4],
            );
        }
    }
    compare(
        &choice.replace("{*} op", "{/} op"),
        &[0, 1, 2, 3, 4, 17, 257],
    );
    let chosen = compare(choice, &[0, 1, 2, 3, 4, 17, 257]);
    // One square, one decimal conversion, both arithmetic arms compiled.
    for bytes in [&[0x49, 0x0f, 0xaf, 0xc5][..], &[0x49, 0xf7, 0xf0][..]] {
        assert_eq!(
            chosen.windows(bytes.len()).filter(|x| *x == bytes).count(),
            1
        );
    }
    let prefix = choice.split("{+} op").next().unwrap();
    let labels = "{{low} >} low$ {{high} >} high$";
    for op in ["==", "<<", ">>", "<<=", ">>="] {
        for args in ["score~ -3", "-3 score~", "score~ argc~", "argc~ score~"] {
            compare(
                &format!("{prefix}{labels}\n{args} {op} low.? high.! //"),
                &[0, 1, 2, 3, 4],
            );
        }
    }
    for n in ["-2147483648", "2147483647"] {
        compare(
            &format!("{prefix}{labels}\nscore~ {n} << low.? high.! //"),
            &[0, 3],
        );
    }
    // Discarding an equal-arm test must not discard the producer of the result.
    compare(
        &format!("{prefix}{{score~ >}} same$ score~ 0 << same.? same.! //"),
        &[0, 3],
    );
    let nested = format!(
        "{prefix}{{score~ 1 + =~ >}} more$ {{score~ 2 * =~ >}} twice$\n\
         {{score~ -3 << more.? twice.! //}} small$ score~ 2 >>= more.? <-? // small."
    );
    compare(&nested, &[0, 1, 2, 3, 4]);
    // A branch that keeps RAX contributes zero bytes before the shared print.
    for (a, b) in [("score~", "score~ 3 * =~"), ("score~ 3 * =~", "score~")] {
        let src =
            format!("{prefix}{{{a} >}} first$ {{{b} >}} second$ score~ 2 >>= first.? second.! //");
        compare(&src, &[0, 2, 3, 4]);
    }
    for word in ["lsum", "lmin", "lmax", "lproduct"] {
        let irregular = literal.replace(
            "lsum >",
            &format!("{word} score#\n{labels}\nscore~ 0 << low.? high.! //"),
        );
        compare(&irregular, &[0, 1, 2, 8]);
    }
    compare(&format!("{prefix}3 score~ * =~ 2 + =~ >"), &[0, 1, 4]);
    let pair = include_str!("../../examples/standalone-pair.s");
    let both = compare(pair, &[0, 1, 2, 3, 4, 5, 6, 7, 127]);
    // One maximum loop and one sum formula. Both arms reuse live registers.
    for code in [
        &[0x4c, 0x0f, 0x4c, 0xc8][..],
        &[0x49, 0x0f, 0xaf, 0xc5][..],
        &[0x49, 0x39, 0xc3][..],
    ] {
        assert_eq!(both.windows(code.len()).filter(|x| *x == code).count(), 1);
    }
    for op in ["==", "<<", ">>", "<<=", ">>="] {
        compare(
            &pair.replace("peak~ >>", &format!("peak~ {op}")),
            &[0, 1, 3, 4, 5, 6, 7],
        );
    }
    compare(&pair.replace("values lsum", "xs lsum"), &[0, 1, 3, 6]);
    compare(
        &pair.replace("total~ peak~", "total~ 7 + =~ peak~"),
        &[0, 1, 5],
    );
    let fixed = sum
        .replace("std/line.s.", "std/line.s.\nargc~ 1 == {ok} >? //")
        .replace("argc~ fill", "513 fill");
    let folded = compare(&fixed, &[0, 1, 2]);
    assert_eq!(folded, compare("argc~ 1 == {ok} >? // 263169 >", &[0, 1]));
    let fraction = include_str!("../../examples/standalone-fraction.s");
    let dyadic = include_str!("../../examples/standalone-dyadic.s");
    let counts = &[0, 1, 2, 3, 4, 9, 257];
    let shared = compare(dyadic, counts);
    assert_eq!(
        shared
            .windows(4)
            .filter(|b| *b == [0xf2, 0x0f, 0x5e, 0xc1])
            .count(),
        1
    );
    compare(&dyadic.replace("score~ 0.5 >>=", "0.5 score~ <<="), counts);
    compare(&choice.replace("2 >>=", "2.5 >>="), counts);
    compare(
        &pair.replace(
            "total~ peak~",
            "total~ 2 / =~ half# peak~ 4 / =~ quarter# half~ quarter~",
        ),
        counts,
    );
    compare(&fraction.replace("8 /", "2 / =~ 4 /"), counts);
    compare(&fraction.replace("8 /", "0.125 *"), counts);
    let decimal = compare(fraction, &[0, 1, 2, 3, 4, 5, 6, 7, 128]);
    assert!(decimal.windows(4).any(|b| b == [0xf2, 0x0f, 0x5e, 0xc1]));
    for d in [2, 4, 8, 16] {
        compare(
            &sum.replace("lsum", &format!("lsum {d} / =~")),
            &[0, 1, 2, 3, 4, 17, 257],
        );
    }
    compare(&literal.replace("lsum", "lsum 256 / =~"), &[0, 1, 4, 9]);
    let tiny = sum
        .replace("2 * =~ 1 +", "0 * =~ 1 -")
        .replace("lsum", "lmin 65536 / =~");
    compare(&tiny, &[0, 1, 4]);
    let selector = include_str!("../../examples/standalone-selector.s");
    let lanes = include_str!("../../examples/standalone-lanes.s");
    let local = include_str!("../../tools/llvm/lane-local.s");
    let stream_counts = &[0, 1, 3, 4, 5, 127, 128, 129, 257];
    let decisions = include_str!("../../examples/standalone-decisions.s");
    let independent = include_str!("../../examples/standalone-independent.s");
    let image = compare(independent, &[0, 1, 3, 4, 5, 6, 7, 8, 128, 257]);
    assert_eq!(
        image
            .windows(4)
            .filter(|b| *b == [0x49, 0x0f, 0x4d, 0xc0])
            .count(),
        2
    );
    assert_eq!(image.windows(2).filter(|b| *b == [0x0f, 0x85]).count(), 1);
    compare(&independent.replace("argc~ fill", "513 fill"), &[0]);
    compare(
        &independent.replace("ys lsum >", "ys o l/ {~o~} >"),
        stream_counts,
    );
    let third = independent
        .replace(
            "⟪xs…⟫",
            "{{*} tailop`} stretch$\n{{z~ 3 ~tailop~ =~} ~} third$\n⟪xs…⟫",
        )
        .replace("x# {+}", "x# {+} tailop` {+}")
        .replace(
            "first. y# second.",
            "x~ 4 == stretch.? // first. y# second. z# third.",
        );
    let three = compare(&third, &[0, 3, 4, 5, 6, 7, 8, 128]);
    assert_eq!(three.windows(2).filter(|b| *b == [0x0f, 0x85]).count(), 1);
    let two = compare(decisions, stream_counts);
    assert_eq!(
        two.windows(4)
            .filter(|b| *b == [0x49, 0x0f, 0x4d, 0xc0])
            .count(),
        2
    );
    assert_eq!(two.windows(2).filter(|b| *b == [0x0f, 0x85]).count(), 1);
    compare(
        &decisions.replace("zs lsum >", "zs o l/ {~o~} >"),
        stream_counts,
    );
    compare(&decisions.replace("argc~ fill", "513 fill"), &[0]);
    let selected = compare(selector, stream_counts);
    // cmovge rax,r8 in the item loop. The script text never enters the ELF.
    assert_eq!(
        selected
            .windows(4)
            .filter(|b| *b == [0x49, 0x0f, 0x4d, 0xc0])
            .count(),
        1
    );
    assert_eq!(
        selected,
        compare(&selector.replace("nested.", "apply. {3 ~op~ =~} ~"), &[4])
    );
    // Both sites use the same selector. A fixed source can fold the whole
    // reduction, even past the usual 256-item unrolling limit.
    assert_eq!(
        compare(&selector.replace("argc~ fill", "513 fill"), &[0]),
        compare("196992 >", &[0])
    );
    compare(local, &[0]);
    for cmp in ["==", "<<", ">>", "<<=", ">>="] {
        compare(
            &selector.replace("3 >>=", &format!("3 {cmp}")),
            &[0, 3, 4, 6],
        );
    }
    compare(&selector.replace("3 >>=", "3.5 >>="), &[0, 4, 5]);
    compare(
        &selector.replace("ys lsum 4 / =~ >", "ys o l/ {~o~} >"),
        stream_counts,
    );
    compare(lanes, stream_counts);
    for d in ["-4", "0.5", "-0.25"] {
        compare(&lanes.replace("4 /", &format!("{d} /")), &[0, 1, 5, 129]);
    }
    for op in ["lsum", "lmin", "lmax"] {
        let src = format!(
            "std/line.s.\n{}",
            lanes.replace("ys o l/ {~o~} >", &format!("ys {op} >"))
        );
        compare(&src, stream_counts);
    }
    // The Linux argument ceiling makes this product exact for every
    // invocation, even though the full signed i32 count would overflow.
    compare(&one.replace("2 * =~ 2 -", "2147483647 *"), &[0, 1, 3, 257]);
    let divergent = include_str!("../../examples/standalone-divergent.s");
    let nested = compare(divergent, &[0, 1, 2, 3, 4, 5, 6, 7, 129]);
    assert_eq!(nested.windows(2).filter(|b| *b == [0x0f, 0x85]).count(), 1);
    assert_eq!(nested.windows(2).filter(|b| *b == [0x49, 0x0f]).count(), 3);
    compare(&divergent.replace("argc~ fill", "513 fill"), &[0]);
    compare(
        &divergent.replace("ys lsum >", "ys lineout l/ {~lineout~} >"),
        stream_counts,
    );
    compare(include_str!("../../examples/standalone-real.s"), counts);
    let balance = include_str!("../../examples/standalone-balance.s");
    for op in ["+", "-", "*", "/"] {
        compare(
            &balance.replace("baseline~ -", &format!("baseline~ {op}")),
            &[0, 1, 2, 4, 17, 129],
        );
    }
    compare(
        &balance.replace("xs lsum 7 /", "weights lproduct 7 /"),
        &[0, 1, 2, 5, 12],
    );
    compare(&balance.replace("xs lsum 7 / =~", "xs lsum"), &[1, 3, 5]);
    let ordered = include_str!("../../examples/standalone-ordered.s");
    compare(ordered, &[0, 1, 2, 5, 17, 129, 513]);
    compare(
        &ordered.replace("lsum", "lproduct"),
        &[0, 1, 2, 3, 6, 17, 129],
    );
    compare(&ordered.replace("argc~ fill", "513 fill"), &[0]);
    compare(&dyadic.replace("0.25 +", "0.1 +"), counts);
    compare(&dyadic.replace("0.5 *", "65536 /"), counts);
    compare(&fraction.replace("8 /", "65536 /"), counts);
    for tail in [
        "3 / =~",
        "0.1 + =~ 0.2 - =~",
        "-0.3 * =~ 7 / =~",
        "5e-324 * =~",
        "1e-300 / =~ 1e-100 / =~",
        "1e-300 / =~ 1e-100 / =~ 0 * =~",
    ] {
        compare(&sum.replace("lsum >", &format!("lsum {tail} >")), counts);
    }
    for op in ["==", "<<", ">>", "<<=", ">>="] {
        compare(
            &choice.replace(
                "score~ 2 >>=",
                &format!("score~ 1e-300 / =~ 1e-100 / =~ 0 * =~ 2 {op}"),
            ),
            counts,
        );
    }
    let before = fs::read(dir.join("image")).unwrap();
    for src in [
        ordered.replace("lsum", "lmin"),
        ordered.replace("lsum", "lmax"),
        lanes.replace("4 /", "3 /"),
        lanes.replace("4 /", "-0.1 /"),
        selector.replace("{*}", "{^}"),
        format!("std/line.s.\n{}",lanes.replace("ys o l/ {~o~} >", "ys lproduct >")),
        fraction.replace("8 /", "0 /"),
        fraction.replace("8 /", "3 / =~ 0 /"),
        choice.replace("2 >>=", "2147483648 >>="),
        choice.replace("{*} op", "{^} op"),
        sum.replace("lsum", "lsum 1000000 * =~ 0 * =~"),
        sum.replace("lsum", "lproduct"),
        sum.replace("2 *", "1000000 *"),
        sum.replace("odds lsum >", "0 acc# odds len #l\n{odds n~ v [l] acc~ {~v~} + =~ acc# acc~ >} step$ len~ step &&& acc~ >"),
        one.replace("2 * =~ 2 -", "2147483647 * =~ 8 *"),
        one.replace("2 * =~ 2 -", "3 /"),
        one.replace("n~ xs l", "n~ > n~ xs l"),
        one.replace("n~ xs l", "n~ 2 + =~ xs l"),
    ] {
        fs::write(dir.join("main.s"), &src).unwrap();
        let out = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(!out.status.success(), "unexpected acceptance: {src}");
        assert_eq!(fs::read(dir.join("image")).unwrap(), before);
    }
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn query_slots_commit_together_and_preview_rolls_back() {
    let dir = sandbox("query");
    let path = dir.join("db.s3db");
    let query = |src: &str, space: &str, dry: bool| {
        fs::write(dir.join("main.s"), src).unwrap();
        let mut args = vec!["query"];
        if dry {
            args.push("--dry")
        }
        args.extend(["db.s3db", space, "main.s"]);
        run(&dir, &args)
    };
    let seed="7 ^seen# {hé llo} ^label@ {α β} ^items l 5 ^items l 42 ^nums l p/b beta db_put p/a alpha db_put";
    assert!(query(seed, "q", true).status.success());
    assert!(!path.exists());
    assert!(query(seed, "q", false).status.success());
    let before = fs::read(&path).unwrap();
    let result = query("key value cols p/ db_keys emit_kvs ^seen~ emit", "q", false);
    assert_eq!(
        String::from_utf8(result.stdout).unwrap(),
        r#"{"cols":["key","value"]}
{"row":["p/a","alpha"]}
{"row":["p/b","beta"]}
{"row":[7]}
"#
    );
    assert!(String::from_utf8_lossy(&before).contains("V6 tα β2 n5"));
    let change = "9 ^seen# p/a gamma db_put p/a db_get >";
    assert_eq!(query(change, "q", true).stdout, b"\n gamma");
    assert!(!query(&format!("{change} 2 <--"), "q", false)
        .status
        .success());
    assert!(!query("p/a bad db_put db_commit", "q", false)
        .status
        .success());
    assert!(!query("s/q/n^seen bad db_put", "q", false).status.success());
    assert_eq!(fs::read(&path).unwrap(), before);
    let read = query(
        "^seen~ ^label~ > ^items o l/ o~ > ^nums o l/ o~ > p/ db_keys > p/a db_get >",
        "q",
        false,
    );
    assert_eq!(
        read.stdout,
        "\n 7 hé llo\n α β 5\n 42\n p/a p/b\n alpha".as_bytes()
    );
    assert_eq!(
        query("^seen; ^seen~ > p/b db_del > p/b db_del >", "other", false).stdout,
        b"\n 1\n 1\n 0"
    );
    assert_eq!(query("^seen~ >", "q", false).stdout, b"\n 7");
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn standalone_system_queries_are_live() {
    use std::process::Stdio;
    use std::time::{SystemTime, UNIX_EPOCH};
    let dir = sandbox("system");
    let now = || {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_millis()
    };
    for word in ["unixnow", "unixms", "monoms", "processid"] {
        fs::write(dir.join("query.s"), format!("std/sys.s. {word} >")).unwrap();
        let result = run(&dir, &["standalone", "query.s", "-o", "query"]);
        assert!(
            result.status.success(),
            "{}",
            String::from_utf8_lossy(&result.stderr)
        );
        let start = now();
        let child = Command::new(dir.join("query"))
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let pid = child.id();
        let output = child.wait_with_output().unwrap();
        assert!(output.status.success());
        let value = String::from_utf8(output.stdout)
            .unwrap()
            .trim()
            .parse::<u128>()
            .unwrap();
        match word {
            "unixnow" => assert!((start / 1000..=now() / 1000).contains(&value)),
            "unixms" => assert!((start..=now()).contains(&value)),
            "processid" => assert_eq!(value, u128::from(pid)),
            _ => assert!(value <= now()),
        }
    }
    for (expr, factor) in [
        ("processid processid + =~", 2),
        ("processid processid - =~", 0),
        ("processid a# processid b# processid b~ + =~ a~ - =~", 1),
        ("processid a# a~ a~ - =~", 0),
    ] {
        fs::write(dir.join("query.s"), format!("std/sys.s. {expr} >")).unwrap();
        let built = run(&dir, &["standalone", "query.s", "-o", "query"]);
        assert!(built.status.success(), "{expr} {:?}", built.stderr);
        let child = Command::new(dir.join("query"))
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let expected = child.id() * factor;
        assert_eq!(
            child.wait_with_output().unwrap().stdout,
            format!("\n {expected}").as_bytes()
        );
    }
    fs::write(
        dir.join("query.s"),
        include_str!("../../examples/standalone-elapsed.s"),
    )
    .unwrap();
    assert!(run(&dir, &["standalone", "query.s", "-o", "query"])
        .status
        .success());
    let image = fs::read(dir.join("query")).unwrap();
    assert_eq!(
        image
            .windows(5)
            .filter(|b| *b == [0xb8, 0xe4, 0, 0, 0])
            .count(),
        2
    );
    let start = std::time::Instant::now();
    let output = Command::new(dir.join("query")).output().unwrap();
    let ms = String::from_utf8(output.stdout)
        .unwrap()
        .trim()
        .parse::<u128>()
        .unwrap();
    assert!(ms <= start.elapsed().as_millis() + 1);
    let sum = |n: usize| format!("std/sys.s. processid {} >", "processid + =~ ".repeat(n - 1));
    fs::write(dir.join("query.s"), sum(8)).unwrap();
    assert!(run(&dir, &["standalone", "query.s", "-o", "query"])
        .status
        .success());
    let before = fs::read(dir.join("query")).unwrap();
    for src in [sum(9), "std/sys.s. processid a# a~ a~ + =~ >".to_owned()] {
        fs::write(dir.join("query.s"), src).unwrap();
        assert!(!run(&dir, &["standalone", "query.s", "-o", "query"])
            .status
            .success());
        assert_eq!(fs::read(dir.join("query")).unwrap(), before);
    }
    fs::write(dir.join("query.s"), "std/sys.s. processid > unixnow >").unwrap();
    assert!(!run(&dir, &["standalone", "query.s", "-o", "query"])
        .status
        .success());
    fs::remove_dir_all(dir).unwrap();
}
#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_walk_reads_and_resumes_until_the_cursor_stops() {
    let dir = sandbox("stream");
    let stream = include_str!("../../examples/byte-stream.s");
    let pair = include_str!("../../examples/byte-walk.s").replace("6162616261 input@", "input <_");
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    let compare = |src: &str, lines: &[&str]| {
        let built = build(src);
        assert!(
            built.status.success(),
            "{}",
            String::from_utf8_lossy(&built.stderr)
        );
        for line in lines {
            fs::write(dir.join("stdin"), line).unwrap();
            let execute = |cmd: &mut Command| {
                cmd.current_dir(&dir)
                    .stdin(fs::File::open(dir.join("stdin")).unwrap())
                    .output()
                    .unwrap()
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            let got = execute(&mut Command::new(dir.join("image")));
            assert!(expected.status.success() && got.status.success());
            assert_eq!(got.stdout, expected.stdout, "input length {}", line.len());
        }
    };
    let boundary = format!("{}6162616261\r\n", "ff".repeat(2047));
    let lines = [
        "",
        "\n",
        "6162616261",
        "616261ff\n",
        "ff61",
        "616261\r\r\n616261",
        "616261FFaB",
        "616261gg",
        "6162610",
        "61\r62",
        "61 2",
        "61\0f",
        &boundary,
    ];
    compare(stream, &lines);
    compare(&pair, &lines);
    compare(&pair.replace("0 pos# 0 state#", "2 pos# 2 state#"), &lines);
    compare(&stream.replace("input <_", "6162616261 input@"), &[""]);
    // The last state and its incoming edge exceed the former 256-item cap.
    let zeros = "0 ".repeat(301);
    let column = |first: usize| {
        (first..first + 300)
            .map(|x| x.to_string())
            .collect::<Vec<_>>()
            .join(" ")
    };
    let large = format!(
        r"{} {{}} labels \l
        {} 300 bases \l
        {} edges \l
        {zeros} failure \l
        {zeros} stops \l
        input <_ 0 pos# 0 state#
        {{~input~}} pos~ state~ labels bases edges failure stops pos state \byte_walk
        pos~ state~ >",
        "61 ".repeat(300),
        column(0),
        column(1)
    );
    compare(&large, &[&"61".repeat(300), &"61".repeat(301)]);
    // Never accept a changed guard or erase additional work from a loop.
    for bad in [
        stream.replace("prev~ >>", "prev~ >>="),
        stream.replace("state~ > scan..", "state~ > extra > scan.."),
        pair.replace("pos~ state~ labels", "1 state~ labels"),
        pair.replace("input <_", "input <_ other <_"),
        pair.replace("input <_", "input <_ input~ ~"),
    ] {
        assert!(!build(&bad).status.success(), "{bad}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn counted_walk_reuses_one_read_and_feeds_numeric_code() {
    let dir = sandbox("tally");
    let example = include_str!("../../examples/byte-count.s");
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    let compare = |src: &str| {
        let built = build(src);
        assert!(
            built.status.success(),
            "{src}\n{}",
            String::from_utf8_lossy(&built.stderr)
        );
        for line in [
            "",
            "61",
            "6162",
            "616261",
            "6162616261ff",
            "61626162616261\r\n",
            "616261gg",
            "f",
        ] {
            fs::write(dir.join("stdin"), line).unwrap();
            let execute = |cmd: &mut Command| {
                let out = cmd
                    .current_dir(&dir)
                    .args(["x", "x"])
                    .stdin(fs::File::open(dir.join("stdin")).unwrap())
                    .output()
                    .unwrap();
                (out.status.code().unwrap(), out.stdout)
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            assert_eq!(
                execute(&mut Command::new(dir.join("image"))),
                expected,
                "{src} on {line}"
            );
        }
    };
    compare(example);
    // Dense overlaps must require constant stack space and only one write.
    fs::write(dir.join("stdin"), format!("61{}", "6261".repeat(100000))).unwrap();
    let out = Command::new(dir.join("image"))
        .stdin(fs::File::open(dir.join("stdin")).unwrap())
        .output()
        .unwrap();
    assert!(out.status.success());
    assert_eq!(out.stdout, b"\n 100000");
    let score = include_str!("../../examples/byte-score.s");
    compare(include_str!("../../examples/byte-rating.s"));
    compare(&example.replace("1 <--!", "2 <--!"));
    // 65 distinct numeric values exceed the evaluator's finite domain.
    // The lookup retains an absence check even for a complete column.
    let wide = format!(
        "61 {} labels \\l\n{} bases \\l\n64 edges \\l\n{} failure \\l\n{} stops \\l\n{} weights \\l\ninput <_{}",
        "{} ".repeat(64), "0 ".repeat(65), "0 ".repeat(65), "1 ".repeat(65),
        (0..65).map(|n| n.to_string()).collect::<Vec<_>>().join(" "),
        score.split_once("input <_").unwrap().1,
    );
    compare(&wide);
    assert!(!build(&wide.replace("64 weights", "weights")).status.success());
    assert!(!build(&wide.replace("64 weights", "64.5 weights")).status.success());
    compare(&score.replace("1 <--!", "0 <--!"));
    compare(&score.replace("1 <--!", "255 <--!"));
    for (src, factor) in [(score, 3), (example, 7), (score, -2)] {
        let captured = src
            .replace(
                "input <_",
                &format!("argc~ 256 % =~ {factor} * =~ 17 + =~ status# input <_"),
            )
            .replace("1 <--!", "status~ <--!");
        compare(&captured);
    }
    compare(&example.replace("1 <--!", "argc~ <--!"));
    assert!(!build(&score.replace("1 <--!", "hits~ <--!"))
        .status
        .success());
    let diagnostic = example
        .replace(
            "{pos~ prev#",
            "{{malformed λ} > 64 <--} failed$\n{pos~ prev#",
        )
        .replace("1 <--! //", "failed.! //")
        .replace("0 pos# 0 state#", "2 pos# 2 state#");
    compare(&diagnostic.replace("64 <--", "prev~ <--"));
    compare(&diagnostic.replace("64 <--", "argc~ <--"));
    compare(&diagnostic.replace("input <_", "argc~ 256 % =~ 3 * =~ 17 + =~ status# input <_")
        .replace("64 <--", "status~ <--"));
    compare(&diagnostic);
    let resume = include_str!("../../examples/byte-resume.s");
    compare(resume);
    compare(&resume.replace("invalid hex", &"λ".repeat(150)).replace("{short input} > ", ""));
    compare(&resume.replace("{invalid hex} > ", "").replace("65 <--", "0 <--"));
    let (preflight, _) = resume.split_once("2 pos#").unwrap();
    let (_, guards) = preflight.split_once("input <_").unwrap();
    compare(&score.replace("input <_", &format!("input <_{guards}"))
        .replace("0 pos#", "2 pos#").replace("1 <--!", "outside.!"));
    for invalid in [
        resume.replace("2 pos#", "4294967295 pos#"),
        resume.replace("64 <--", "argc~ <--"),
        resume.replace("histogram byte_hist", "histogram byte_hist histogram~ >"),
        resume.replace("outside.! //", "//"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    compare(&diagnostic.replace("malformed λ", &"x".repeat(150)));
    for expr in [
        "hits~ score~ * =~ >",
        "score~ 2 / =~ aa# hits~ 0.25 * =~ bb# aa~ bb~ + =~ >",
        "hits~ 2 + =~ aa# score~ 3 - =~ bb# aa~ bb~ * =~ >",
        "hits~ 2 * =~ score~ - =~ 5 >> {hi} >? {lo} >! //",
        "score~ 2 * =~ hits~ - =~ aa# hits~ score~ + =~ bb# aa~ bb~ >> {hi} >? {lo} >! //",
        "hits~ argc~ + =~ aa# score~ 3 * =~ bb# aa~ bb~ + =~ >",
        "hits~ 2 / =~ aa# score~ 2 / =~ bb# aa~ bb~ * =~ >",
        "hits~ 3 * =~ score~ - =~ nscore# {nscore~ >} large$ {hits~ >} small$ nscore~ 8 >> large.? small.! //",
    ] {
        compare(&score.replace("hits~ score~ >", expr));
    }
    // Both operands fit, but their worst-case product cannot be exact.
    let overflow = score.replace("hits~ score~ >", "hits~ 32 * =~ score~ * =~ >");
    assert!(!build(&overflow).status.success());
    for output in [
        "hits~ score~ >",
        "score~ hits~ >",
        "hits~ score~ + =~ >",
        "hits~ score~ - =~ >",
        "score~ hits~ - =~ >",
        "hits~ score~ >> {win} >? {loss} >! //",
        "score~ 0 << hits~ >? score~ >! //",
        "score~ 3 * =~ >",
    ] {
        compare(&score.replace("hits~ score~ >", output));
    }
    compare(&score.replace("input <_", "6162616261 input@"));
    compare(&score.replace("0 pos# 0 state#", "2 pos# 2 state#"));
    compare(&score.replace("1 <--! //", ""));
    compare(&score.replace(
        r"0 weight@ weights state~ weight \[l]
 score~ {~weight~} + =~ score#",
        "state~ 1 == score;? //",
    ));
    // The paired table stores i32 deltas, but each total must stay 64-bit.
    compare(&score.replace("0 2 0 -3", "0 100000 0 -100000"));
    fs::write(dir.join("stdin"), "61".repeat(50000)).unwrap();
    let out = Command::new(dir.join("image"))
        .stdin(fs::File::open(dir.join("stdin")).unwrap())
        .output()
        .unwrap();
    assert!(out.status.success());
    assert_eq!(out.stdout, b"\n 0 5000000000");
    for bad in [
        score.replace("0 2 0 -3", "0 536870913 0 -3"),
        score.replace("0 2 0 -3", "0 2.5 0 -3"),
        score.replace("0 2 0 -3", "0 2 7 -3"),
        score.replace("0 2 0 -3", "0 2 0"),
        score.replace("0 score#", "1 score#"),
    ] {
        assert!(!build(&bad).status.success(), "{bad}");
    }
    for output in [
        "hits~ 3 * =~ 7 - =~ >",
        "hits~ 3 / =~ >",
        "hits~ argc~ + =~ >",
        "hits~ 2 >>= {many} >? {few} >! //",
        "{hits~ 7 * =~ >} high$\n{hits~ 1 + =~ >} low$\nhits~ 2 >>= high.? low.! //",
        "hits~ 0 == 7 <--? // hits~ 2 * =~ >",
    ] {
        compare(&example.replace("hits~ >", output));
    }
    compare(&example.replace("0 pos# 0 state#", "2 pos# 2 state#"));
    compare(&example.replace("1 <--! //", ""));
    compare(&example.replace("input <_", "6162616261 input@"));
    let multi = example.replace("0 0 0 1 stops", "0 2 0 1 stops");
    compare(&multi);
    compare(&multi.replace("state~ 3 ==", r"0 hit@ stops state~ hit \[l] {~hit~} 0 >>"));
    // Width 256 puts state 128 just beyond the 15-bit row-offset limit.
    // Force both layouts to follow a transition to the very last state.
    let alphabet: String = (0..256).map(|b| format!("{b:02x}")).collect();
    for last in [127, 128] {
        let tables = format!(
            r"{{{alphabet}}} {}labels \l
            {}bases \l
            {}edges \l
            {}failure \l
            {}1 stops \l",
            "{} ".repeat(last),
            "0 ".repeat(last + 1),
            format!("{last} ").repeat(256),
            "0 ".repeat(last + 1),
            "0 ".repeat(last)
        );
        let body = &example[example.find("input <_").unwrap()..];
        compare(&format!(
            "{tables}\n{}",
            body.replace("state~ 3 ==", &format!("state~ {last} =="))
        ));
    }
    // A final non-stop may advance the cursor. Never count every transition
    // into it. Altered guards, extra effects and unmatched exits also reject.
    for bad in [
        example.replace("state~ 3 ==", "state~ 1 =="),
        example.replace("prev~ >>", "prev~ >>="),
        example.replace("0 hits#", "1 hits#"),
        example.replace("1 <--!", "256 <--!"),
        example.replace("hits;?", "extra > hits;?"),
        example.replace("state~ 3 ==", r"0 hit@ bases state~ hit \[l] {~hit~} 0 >>"),
    ] {
        assert!(!build(&bad).status.success(), "{bad}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn finite_laws_check_before_emission_and_erase() {
    let dir = sandbox("laws");
    let source = include_str!("../../examples/laws.s");
    let file = dir.join("main.s");
    fs::write(&file, source).unwrap();
    let image = |name: &str| run(&dir, &["standalone", "main.s", "-o", name]);
    let built = image("checked");
    assert!(
        built.status.success(),
        "{}",
        String::from_utf8_lossy(&built.stderr)
    );
    let expected = fs::read(dir.join("checked")).unwrap();
    let out = run(&dir, &["run", "main.s"]);
    assert!(out.status.success());
    assert_eq!(out.stdout, b"\n 127");
    let plain = source
        .lines()
        .filter(|s| !s.ends_with(" law"))
        .collect::<Vec<_>>()
        .join("\n");
    fs::write(&file, plain).unwrap();
    assert!(image("plain").status.success());
    assert_eq!(expected, fs::read(dir.join("plain")).unwrap());

    for (src, msg) in [
        (source.replace("0 84", "0 85"), "counterexample at x=85"),
        (source.replace("3 *", "4 *"), "counterexample at x=64"),
        (
            "{order} {x -1 0 y 1 2} {x~ y~ + =~ 1 <<} law".into(),
            "x=-1, y=2",
        ),
        ("{empty} {x 2 1} {1 1 ==} law".into(), "empty range"),
        (
            "{large} {x -2147483648 2147483647} {1 1 ==} law".into(),
            "65536",
        ),
        (
            "{read} {x 0 1} {input <_ 1 1 ==} law".into(),
            "pure numeric",
        ),
        (
            "{missing} {x 0 1} {y~ 1 ==} law".into(),
            "undefined variable",
        ),
        ("{div} {x -1 1} {1 x~ / =~ 1 <<=} law".into(), "non-finite"),
    ] {
        fs::write(&file, src).unwrap();
        for result in [image("checked"), run(&dir, &["run", "main.s"])] {
            let err = String::from_utf8_lossy(&result.stderr);
            assert!(
                !result.status.success() && err.contains(msg),
                "{msg}: {err}"
            );
        }
        assert_eq!(expected, fs::read(dir.join("checked")).unwrap());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn guarded_laws_isolate_inputs_and_only_fold_total_proofs() {
    let dir = sandbox("guarded-laws");
    let source = include_str!("../../examples/guarded-law.s");
    let build = |text: &str| {
        fs::write(dir.join("main.s"), text).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    assert!(build(source).status.success());
    let image = fs::read(dir.join("image")).unwrap();
    assert!(build("{bounded} >").status.success());
    assert_eq!(image, fs::read(dir.join("image")).unwrap());
    for src in [
        "{safe} {x 0 2} {x~ 0 >>} requires {1 x~ / =~ 0 >>} law {ok} >",
        "{reset} {x 1 2} {0 x# x~ 0 ==} requires {x~ 0 >>} law {ok} >",
    ] {
        let out = build(src);
        assert!(
            out.status.success(),
            "{}",
            String::from_utf8_lossy(&out.stderr)
        );
    }
    for (bad, msg) in [
        (source.replace("x~ 85 <<", "x~ 86 <<"), "x=85"),
        (source.replace("x~ 85 <<", "x~ 0 <<"), "excludes every case"),
        (
            "{b.} a$ {a.} b$ {cycle} {x 0 1} {a. 1 ==} law".into(),
            "recursive law",
        ),
        (
            "{guard} {x 0 1} {1 x~ / =~ 0 >>} requires {1 1 ==} law".into(),
            "non-finite precondition",
        ),
        (
            "{guard} {x 0 1} {x~ y# 1 1 ==} requires {y~ 0 >>=} law".into(),
            "undefined variable",
        ),
        (
            source.replace("766 <<= {bounded}", "256 << {bounded}"),
            "varies across",
        ),
    ] {
        let out = build(&bad);
        let err = String::from_utf8_lossy(&out.stderr);
        assert!(!out.status.success() && err.contains(msg), "{bad}: {err}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn guarded_entry_proofs_require_coverage_and_stable_bindings() {
    let dir = sandbox("law-call");
    let source = include_str!("../../examples/law-call.s");
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    assert!(build(source).status.success());
    let bytes = fs::read(dir.join("image")).unwrap();
    assert_eq!(run(&dir, &["run", "main.s"]).stdout, b"\n fits");
    assert!(build("{fits} >").status.success());
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    for assignment in [
        "7 before# argc~ 16 % =~ x# 9 after# argc~ 17 % =~ other#",
        "argc~ 17 % =~ x# 9 other# argc~ 16 % =~ x#",
    ] {
        let src = source.replace("argc~ 16 % =~ x#", assignment);
        assert!(build(&src).status.success(), "{src}");
        assert_eq!(bytes, fs::read(dir.join("image")).unwrap(), "{src}");
        #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
        for n in [0, 15, 16, 17] {
            let args = vec!["x"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let got = Command::new(dir.join("image")).args(args).output().unwrap();
            assert!(expected.status.success() && got.status.success());
            assert_eq!(got.stdout, expected.stdout, "{src} with {n} arguments");
        }
    }
    assert!(build(&source.replace("x# curve.", "x# 30 x# curve.")).status.success());
    let rebound = fs::read(dir.join("image")).unwrap();
    assert!(build("{overflow} >").status.success());
    assert_eq!(rebound, fs::read(dir.join("image")).unwrap());
    for src in [
        source.replace("x# curve.", "x# 9 other# argc~ 17 % =~ x# curve."),
        source.replace("x# curve.", "x# 9 other# {x~ x~ * =~ 300 +} square$ curve."),
        source.replace("x# curve.", "x# 9 other# {square. =~ 300 +} curve$ curve."),
        source.replace("16 %", "17 %"),
        source.replace("x~ 16 <<", "x~ 15 <<"),
        source.replace("argc~", "{x~ x~ * =~ 300 +} square$ argc~"),
        source.replace("x# curve. =~ 256", "x# curve. =~ 200"),
        source.replace("x# curve.", "x# square."),
        source.replace("square. =~ 1 +", "1 square. =~ 1 +"),
    ] {
        assert!(!build(&src).status.success(), "{src}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn entry_proofs_require_joint_coverage_of_latest_inputs() {
    let dir = sandbox("law-product");
    let source = "{x~ y~ *} area$
{small area} {x -1 5 y 0 5} {x~ y~ + =~ 8 <<} requires {area. =~ 13 <<} law
argc~ 5 % =~ y# 7 other# argc~ 4 % =~ x# area. =~ 13 << {fits} >? // {overflow} >! //";
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    assert!(build("{fits} >").status.success());
    let bytes = fs::read(dir.join("image")).unwrap();
    let result = build(source);
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..20 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout, "{n} arguments");
    }
    // Both axes arrive via copies. Overwriting the original slot after
    // copying leaves the snapshot unchanged.
    let copied = source.replace("=~ y#", "=~ tmp# tmp~ saved# 9 tmp# saved~ y#")
        .replace("=~ x#", "=~ tmp# tmp~ x# 8 tmp#");
    let result = build(&copied);
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..20 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout, "copied inputs, {n} arguments");
    }
    for invalid in [
        copied.replace("tmp~ x#", "9 tmp# tmp~ x#"),
        copied.replace("tmp~ x#", "argc~ 5 % =~ tmp# tmp~ x#"),
        copied.replace("tmp~ x#", "tmp~ x# saved~ x#"),
        copied.replace("saved~ y#", "unknown~ y#"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let shifted = source.replace("=~ x#", "=~ raw# raw~ 1 - =~ tmp# tmp~ x#");
    let result = build(&shifted);
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..20 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout);
    }
    assert!(build(&shifted.replace("tmp~ x#", "tmp~ 1 + =~ x#")).status.success());
    for delta in ["2 -", "1 +", "0.5 +", "2147483647 +"] {
        assert!(!build(&shifted.replace("raw~ 1 -", &format!("raw~ {delta}"))).status.success());
    }
    let derived = include_str!("../../examples/law-derived.s");
    let result = build(derived);
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..12 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout, "shared remainder, {n} arguments");
    }
    for invalid in [
        derived.replace("x 1 11", "x 1 10"),
        derived.replace("y 1 6", "y 1 5"),
        derived.replace("raw~ shifted~", "8 shifted# raw~ shifted~"),
        derived.replace("raw~ shifted~", "argc~ 5 % =~ raw# raw~ shifted~"),
        derived.replace("x~ raw~ -", "x~ shifted~ -"),
        derived.replace("raw~ shifted~", "raw~ 2147483642 + =~ big# big~ raw~ + =~ bad# raw~ shifted~"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let mixed = include_str!("../../examples/law-mixed.s");
    let built = build(mixed);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..24 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout, "mixed periods, {n} arguments");
    }
    for invalid in [
        mixed.replace("x 0 8", "x 0 7"), // first uncovered sum at argc = 11
        mixed.replace("4 %", "5 %"),   // odd sum at argc = 5
        mixed.replace("99 fast#", "99 fast# slow~ x#"),
        mixed.replace("99 fast#", "x~ 2147483640 + =~ huge# huge~ 2147483640 - =~ x#"),
        mixed.replace("99 fast#", "argc~ 65521 % =~ wide# wide~ x~ + =~ huge# huge~ wide~ - =~ x#"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let product = include_str!("../../examples/law-product.s");
    let regions = include_str!("../../examples/law-product-regions.s");
    for program in [
        regions.to_string(),
        product.to_string(),
        product.replace("centered~ fast~", "fast~ centered~"),
        product.replace("centered~ fast~", "fast~ fast~"),
    ] {
        let result = build(&program);
        assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
        assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
        #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
        for n in 0..12 {
            let args = vec!["x"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let got = Command::new(dir.join("image")).args(args).output().unwrap();
            assert!(expected.status.success() && got.status.success());
            assert_eq!(got.stdout, expected.stdout, "product with {n} arguments");
        }
    }
    for invalid in [
        // The missing point is internal to the total range. A guard
        // may also miss a reachable pair despite covering its x value.
        regions.replace("x 3 4", "x 3 3"),
        regions.replace("y 0 3 x 3 4", "y 0 1 x 3 4"),
        regions.replace("y~ 3 ==", "y~ 1 =="),
        regions.replace("product~ x#", "1 product# product~ x#"),
        regions.replace("0 product#", "0 x#"),
        product.replace("x -4 9", "x -4 8"),
        product.replace("x -4 9", "x -3 9"),
        product.replace("6 %", "5 %"),
        product.replace("centered~ fast~", "3 fast# centered~ fast~"),
        product.replace("centered~ fast~", "argc~ 65521 % =~ wide# wide~ fast~"),
        product.replace("centered~ fast~", "fast~ 500000000 * =~ big# big~ fast~ * =~ temp# temp~ 0 * =~ wipe# centered~ fast~"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let interval = include_str!("../../examples/law-interval.s");
    // At argc 11 the product is 15. The last safe stride leaves
    // enough room for the end of the interval as well as its start.
    for program in [interval.to_owned(), interval.replace("4096", "143165575")] {
        let built = build(&program);
        assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
        assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
        #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
        for n in 0..12 {
            let args = vec!["x"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let got = Command::new(dir.join("image")).args(args).output().unwrap();
            assert!(expected.status.success() && got.status.success());
            assert_eq!(got.stdout, expected.stdout, "chained interval with {n} arguments");
        }
    }
    for invalid in [
        interval.replace("4096", "143165576"), // start fits, stop overflows
        interval.replace("4096", "143165577"), // start already overflows
        interval.replace("width 0 15", "width 0 14"),
        interval.replace("stop~ start~", "1 start# stop~ start~"),
        interval.replace("0 cells#", "0 column#"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
        assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    }
    let scaled = include_str!("../../examples/law-scaled.s");
    for program in [
        scaled.to_string(),
        scaled.replace("sample~ -3 *", "-3 sample~ *"),
        scaled.replace("sample~ -3 *", "slow~ -3 *"),
        scaled.replace("sample~ -3 *", "fast~ 0 *"),
    ] {
        let built = build(&program);
        assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
        assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
        #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
        for n in 0..12 {
            let args = vec!["x"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let got = Command::new(dir.join("image")).args(args).output().unwrap();
            assert!(expected.status.success() && got.status.success());
            assert_eq!(got.stdout, expected.stdout, "scaled inputs, {n} arguments");
        }
    }
    for invalid in [
        scaled.replace("x -24", "x -23"),
        scaled.replace("-3 *", "-2 *"),
        scaled.replace("-3 *", "-0.5 *"),
        scaled.replace("sample~ -3 *", "argc~ 10 % =~ sample# sample~ -3 *"),
        scaled.replace("sample~ -3 *", "sample~ 268435456 * =~ big# big~ 0 *"),
        scaled.replace("sample~ -3 *", "slow~ -429496730 * =~ big# big~ 0 *"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    // Six and two share a factor. Odd/even mismatches are unreachable.
    let correlated = source.replace("x -1 5 y 0 5", "x -1 5 y 0 1")
        .replace("x~ y~ + =~ 8 <<", "x~ 2 % =~ y~ ==")
        .replace("5 %", "2 %").replace("4 %", "6 %").replace("13 <<", "6 <<");
    let built = build(&correlated);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    for n in 0..12 {
        let args = vec!["x"; n];
        let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
        let got = Command::new(dir.join("image")).args(args).output().unwrap();
        assert!(expected.status.success() && got.status.success());
        assert_eq!(got.stdout, expected.stdout);
    }
    // With five and two the first mismatch only appears on the sixth tuple.
    assert!(!build(&correlated.replace("6 %", "5 %")).status.success());
    assert!(!build(&correlated.replace("x# area.", "x# argc~ 5 % =~ x# area.")).status.success());
    // Separate proofs cover the lower and upper strips of the same plane.
    let strips = source.replace(
        "{small area} {x -1 5 y 0 5} {x~ y~ + =~ 8 <<} requires",
        "{low} {x 0 1 y 0 4} {area. =~ 13 <<} law\n{high} {x 2 3 y 0 4}",
    );
    assert!(build(&strips).status.success());
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    for invalid in [
        strips.replace("x 2 3", "x 3 3"),
        strips.replace("x 2 3 y 0 4", "x 2 3 y 0 3"),
        strips.replacen("13 <<", "14 <<", 1),
        strips.replace("x# area.", "x# argc~ 5 % =~ x# area."),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let annotated = include_str!("../../examples/law-strips.s");
    assert!(build(annotated).status.success());
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    assert!(!build(&annotated.replace("The second strip", "~x~")).status.success());
    assert!(!build(&annotated.replace("The second strip starts where the first ended.} //",
        "x~ y~ +} area$")).status.success());
    // Reversed axes have unequal widths and a nonzero lower bound.
    // A guard hole on y=4 must not disappear by assigning it x's width.
    for invalid in [
        annotated.replace("y 0 4 x 2 3", "y 0 3 x 2 3"),
        annotated.replace("y 0 4 x 2 3}", "y 0 4 x 2 3} {y~ 4 <<} requires"),
        annotated.replace("y 0 4 x 2 3", "y 0 4 x 3 3"),
        annotated.replacen("13 <<", "14 <<", 1),
        annotated.replace("argc~ 4 % =~ x#", "argc~ 4 % =~ x# argc~ 5 % =~ x#"),
        annotated.replace("argc~ 4 % =~ x#", "argc~ 4 % =~ x# 9 y#"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let guarded = annotated.replace("y 0 4 x 2 3}", "y -1 5 x 2 3} {y~ 5 <<} requires");
    assert!(build(&guarded).status.success());
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    // Shift only the second axis. The high strip declares it first.
    let offset = annotated.replace("y 0 4", "y -1 3")
        .replace("=~ y#", "=~ raw# raw~ 1 - =~ y#")
        .replace("y -1 3 x 2 3}", "y -1 4 x 2 3} {y~ 4 <<} requires");
    assert!(build(&offset).status.success());
    assert_eq!(bytes, fs::read(dir.join("image")).unwrap());
    assert!(!build(&offset.replace("y~ 4 <<", "y~ 3 <<")).status.success());
    assert!(!build(&offset.replace("raw~ 1 -", "raw~ 2 -")).status.success());
    // Both axes individually admit 4, but (4, 4) violates the guard.
    for src in [
        source.replace("4 %", "5 %"),
        source.replace("other#", "other# argc~ 6 % =~ y#"),
        source.replace("y 0 5", "y 1 5"),
        source.replace("x# area.", "x# 9 y# area."),
    ] {
        assert!(!build(&src).status.success(), "{src}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn field_counts_use_one_live_line_and_feed_native_arithmetic() {
    let dir = sandbox("fields");
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "main.s", "-o", "image"])
    };
    let count = "mask <_ {~mask~} stops /l stops count #l";
    for suffix in ["count~ >", "count~ 1 - =~ 32 * =~ 32768 << {short} >? // {wide} >! //"] {
        let result = build(&format!("{count} {suffix}"));
        assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
        for input in [
            "".to_owned(),
            "\r\nignored words".to_owned(),
            "a\tb\u{b}c\u{c}d\r e  f\nignored".to_owned(),
            "a\u{85}b\u{a0}c\u{1680}d\u{2000}e\u{200a}f\u{2028}g\u{2029}h\u{202f}i\u{205f}j\u{3000}k".to_owned(),
            format!("{}\u{2009}🌍\u{200b}x", "x".repeat(4095)),
            format!("{}🌍 b", "x".repeat(4094)),
            "0 ".repeat(1024),
            "1 ".repeat(1025),
            "1 0 ".repeat(16384),
        ] {
            fs::write(dir.join("stdin"), &input).unwrap();
            let execute = |cmd: &mut Command| {
                cmd.current_dir(&dir)
                    .stdin(fs::File::open(dir.join("stdin")).unwrap())
                    .output()
                    .unwrap()
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            let actual = execute(&mut Command::new(dir.join("image")));
            assert!(expected.status.success() && actual.status.success());
            assert_eq!(actual.stdout, expected.stdout, "{suffix}, {} bytes", input.len());
        }
    }
    for suffix in ["lb <_ lc <_ ld <_ lelem <_ lf <_ lg <_ h <_ i <_ count~ >", "stops 0 x [l] {~x~} >"] {
        assert!(!build(&format!("{count} {suffix}")).status.success());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn live_lines_retain_keys_and_counts_across_buffer_boundaries() {
    let dir = sandbox("live-lines");
    let check = |source: &str, inputs: &[&str]| {
        fs::write(dir.join("main.s"), source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{source}: {}", String::from_utf8_lossy(&built.stderr));
        for input in inputs {
            fs::write(dir.join("input"), input).unwrap();
            let execute = |cmd: &mut Command| {
                cmd.current_dir(&dir)
                    .stdin(fs::File::open(dir.join("input")).unwrap())
                    .output().unwrap()
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            let actual = execute(&mut Command::new(dir.join("image")));
            assert!(expected.status.success() && actual.status.success());
            assert_eq!(actual.stdout, expected.stdout, "{source}, {} bytes", input.len());
        }
    };
    check(
        "a <_ lb <_ lc <_ ld <_ lelem <_ lf <_ lg <_ h <_ \
         {~a~} 1 pa byte_le 2 <--! // {~pa~} da byte_uint {~da~} x# \
         {~h~} 2 ph byte_le 2 <--! // {~ph~} dh byte_uint {~dh~} y# y~ x~ >",
        &["255\n\n\n\n\n\n\n65535", "+00\n\n\n\n\n\n\n+0003"],
    );
    let lines = "mode <_ left <_ right <_ {~left~} aa /l aa a #l {~right~} bb /l bb b #l";
    let inputs = [
        "unit\nx y\nz\nextra\n", "unit\r\r\nx\ny z\r\n", "\n\nx y z", "unit\nx", "",
        "other\none two three\nfour five", "weighted\none\ntwo three",
    ];
    check(&format!("{lines} {{~mode~}} unit = a~ b~ >? // b~ a~ >! //"), &inputs);
    check(&format!("{lines} b~ a~ - =~ >"), &inputs);
    check(&format!("{lines} a~ b~ + =~ >"), &[
        &format!("unit\n{}\u{2009}a\nb c", "x".repeat(4089)),
        &format!("unit\n{}\nx y", "a".repeat(4090)),
        &format!("unit\n{}\nx y", "a".repeat(4091)),
    ]);
    check("a <_ lb <_ lc <_ ld <_ lelem <_ lf <_ lg <_ h <_ {~a~} aa /l aa x #l \
           {~h~} hh /l hh y #l {~h~} {abcdefgh} = y~ x~ >? // x~ y~ >! //",
          &["a b\n\n\n\n\n\n\nabcdefgh", "a b\n\n\n\n\n\n\nabcdefghX\n"]);
    check("x <_ {~x~} xs /l xs first #l x <_ {~x~} ys /l ys last #l first~ last~ >",
          &["one two\nthree", "\nend", "one two\n"]);
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn checked_decimal_lines_match_the_machine() {
    let dir = sandbox("decimal-lines");
    for size in [1, 2] {
        let source = format!(
            "width <_ {{~width~}} {size} packed byte_le 2 <--! //\n\
             {{~packed~}} decoded byte_uint {{~decoded~}} >"
        );
        fs::write(dir.join("main.s"), &source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
        for input in [
            "", "\n", "+", "0", "255", "256", "65535", "65536", "655360", "4294967297",
            "-1", " 1", "1 ", "1.0", "1e2", "１２", "++2", "1\r2", "+00015\r\r\n",
            &format!("+{}255\r\n", "0".repeat(4094)),
            &format!("{}1", "9".repeat(8192)),
        ] {
            fs::write(dir.join("input"), input).unwrap();
            let execute = |cmd: &mut Command| {
                cmd.current_dir(&dir)
                    .stdin(fs::File::open(dir.join("input")).unwrap())
                    .output()
                    .unwrap()
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            let actual = execute(&mut Command::new(dir.join("image")));
            assert_eq!(actual.status.code(), expected.status.code(), "{size}, {:.20}", input);
            assert_eq!(actual.stdout, expected.stdout, "{size}, {:.20}", input);
        }
        fs::write(dir.join("main.s"), source.replace("2 <--! //", "")).unwrap();
        assert!(!run(&dir, &["standalone", "main.s", "-o", "unsafe"]).status.success());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_unit_stage_emits_checked_little_endian_cells() {
    let dir = sandbox("walk-unit");
    let built = Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(&dir)
        .env("PATH", "")
        .args(["stages", "--unit", "-o", "."])
        .output()
        .unwrap();
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    let execute = |input: &str| {
        fs::write(dir.join("input"), input).unwrap();
        Command::new(dir.join("walk-unit"))
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output()
            .unwrap()
    };
    let compact = execute("unit\n32\n0 1 1");
    assert!(compact.status.success());
    assert_eq!(compact.stdout, b"\n 0\n 0000\n 2080\n 4080");
    let wide = execute(&format!("unit\n256\n{}1", "0 ".repeat(128)));
    assert!(wide.status.success());
    assert!(wide.stdout.starts_with(b"\n 256\n 0000\n 0100"));
    assert!(wide.stdout.ends_with(b"\n 8080"));
    for input in ["unit\n2\n", "unit\n1\n0 10", "unit\n257\n1", "weighted\n2\n0"] {
        let bad = execute(input);
        assert_eq!(bad.status.code(), Some(2));
        assert!(bad.stdout.is_empty());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn weighted_stage_validates_both_columns_before_writing() {
    let dir = sandbox("walk-weighted");
    let built = Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(&dir)
        .env("PATH", "")
        .args(["stages", "--weighted", "-o", "."])
        .output()
        .unwrap();
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    let execute = |input: &str| {
        fs::write(dir.join("input"), input).unwrap();
        Command::new(dir.join("walk-weighted"))
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output()
            .unwrap()
    };
    let pair = execute("weighted\n32\n0 1\n0 -2147483648\n0 2147483647");
    assert!(pair.status.success());
    assert_eq!(pair.stdout, b"\n 32\n 0000\n 0180\n 0000000000000000\n 00000080ffffff7f");
    let split = execute(&format!("weighted\n1\n1\n{}-3\u{2009}\r\n+2", " ".repeat(4082)));
    assert!(split.status.success());
    assert_eq!(split.stdout, b"\n 1\n 0080\n fdffffff02000000");
    for columns in ["1\n", "1 2\n3", "-2147483649\n0", "0\n2147483648", "+\n0", "1\n-"] {
        let bad = execute(&format!("weighted\n2\n1\n{columns}\n"));
        assert_eq!(bad.status.code(), Some(2), "{columns}");
        assert!(bad.stdout.is_empty());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn conditional_list_stores_preserve_values_and_visible_discards() {
    let dir = sandbox("list-joins");
    let stores = r"10 20 xs l
        xs original lcopy
        argc~ 0 == 70 xs 0 l=? //
        argc~ 0 == 90 xs -1 l=! //
        xs 0 a [l] xs 1 b [l] original 0 saved [l]
        {~a~} {~b~} {~saved~} >
        argc~ 0 == 12 x#? //
        {yes} >? // {no} >! //
        {~x~} >
        {>} '//' ><
        argc~ 0 == {visible} flag@? //";
    let indices = r"10 20 30 xs l
        xs original lcopy
        0 idx# argc~ 0 == -1 idx#? //
        argc~ 2 == 3 idx#? //
        argc~ 3 == -4 idx#? //
        argc~ 4 == 1 idx#? //
        90 xs idx~ l=
        {absent} changed@ {absent} saved@
        xs idx~ changed [l]
        original idx~ saved [l]
        xs 0 a [l] xs 1 b [l] xs 2 c [l]
        {~changed~} {~saved~} {~a~} {~b~} {~c~} >";
    let rows = r"{0000 0100} {0200 0380} rows l
        rows backup lcopy
        0 idx# argc~ 0 == -1 idx#? //
        {0480 0500} rows idx~ l=
        rows idx~ changed [l]
        backup idx~ saved [l]
        rows packed l/
        {~changed~} {~saved~} {~packed~} >";
    let inherit = include_str!("../../examples/standalone-inherit.s");
    for source in [stores, indices, rows, inherit] {
        fs::write(dir.join("main.s"), source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
        for n in 0..=4 {
            let args = vec!["extra"; n];
            let expected = run(&dir, &[&["run", "main.s"][..], &args].concat());
            let actual = Command::new(dir.join("image")).args(&args).output().unwrap();
            assert!(expected.status.success() && actual.status.success());
            assert_eq!(actual.stdout, expected.stdout, "{source}, argc={n}");
        }
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn live_list_indices_and_counted_writes_match_the_machine() {
    let dir = sandbox("live-list");
    let head = "input <_ {~input~} 2 packed byte_le 2 <--! //
        {~packed~} decoded byte_uint {~decoded~} raw# raw~ 5 - =~ idx#
        -2147483648 -20 30 2147483647 xs l";
    let read = format!("{head} xs idx~ item [l] {{~item~}} >");
    let write = format!("{head} -99 xs idx~ l= 77 xs -1 l= xs result l/ {{~result~}} >");
    let saved = format!("{head} -99 xs idx~ l= xs copy lcopy 66 xs idx~ l=
        {{-5}} item@ copy idx~ item [l] {{~item~}} >");
    let decimal = &["", "0", "1", "3", "4", "5", "6", "7", "8", "9", "65535", "65536", "-1", "bad"];
    let words = &["", "a", "a b", "a b c", "a b c d", "a b c d e f"];
    for (source, inputs) in [
        (read.as_str(), decimal.as_slice()),
        (write.as_str(), decimal.as_slice()),
        (saved.as_str(), decimal.as_slice()),
        (include_str!("../../examples/standalone-fill.s"), words.as_slice()),
        ("10 20 30 xs l { 75 xs n~ l= } mark$ argc~ mark &&&
          xs argc~ item [l] {~item~} >", words.as_slice()),
    ] {
        fs::write(dir.join("main.s"), source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{source}: {}", String::from_utf8_lossy(&built.stderr));
        for input in inputs {
            fs::write(dir.join("input"), input).unwrap();
            let execute = |cmd: &mut Command| {
                cmd.current_dir(&dir)
                    .args(input.split_whitespace())
                    .stdin(fs::File::open(dir.join("input")).unwrap())
                    .output().unwrap()
            };
            let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
            let actual = execute(&mut Command::new(dir.join("image")));
            assert_eq!(actual.status.code(), expected.status.code(), "{source}, {input}");
            assert_eq!(actual.stdout, expected.stdout, "{source}, {input}");
        }
    }
    for source in [
        "{0000} {0100} xs l xs argc~ item [l] {~item~} >",
        "10 20 xs l { 75 xs n~ l= n~ > } mark$ argc~ mark &&& xs result l/ {~result~} >",
        "10 20 xs l { 75 xs n~ 1 + =~ l= } mark$ argc~ mark &&& xs result l/ {~result~} >",
    ] {
        fs::write(dir.join("main.s"), source).unwrap();
        assert!(!run(&dir, &["standalone", "main.s", "-o", "unsupported"]).status.success(), "{source}");
        assert!(!dir.join("unsupported").exists());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_row_transfers_preserve_sources_and_checked_indices() {
    let dir = sandbox("row-transfers");
    let transfer = include_str!("../../examples/standalone-transfer.s");
    let inputs = ["", "a", "a b", "a b c"];
    // Cross the output buffer's 128-item flush boundary.
    let mut wide = transfer.to_owned();
    for (base, old) in ["0000 0100", "0200 0380", "0400 0500", "0000 0000"].iter().enumerate() {
        let cells = (0..129).map(|i| format!("{:04x}", base * 256 + i))
            .collect::<Vec<_>>().join(" ");
        wide = wide.replace(old, &cells);
    }
    for (source, rest) in [
        (transfer, &inputs[..]),
        (wide.as_str(), &inputs[..]),
        // The destination index and the source index are both indirect.
        // A missed read retains a negative index or the old item.
        ("a <_ b <_ c <_
         {~a~} aa /l aa i #l {~b~} bb /l bb j #l {~c~} cc /l cc k #l
         -1 -3 3 indices l
         {-4} from@ indices i~ from [l]
         {0} dest@ indices j~ dest [l]
         -2147483648 0 2147483647 xs l
         73 xs k~ l=
         {-55} saved@ xs from~ saved [l]
         99 xs k~ l=
         {~saved~} xs dest~ l=
         xs result l/ {~result~} >", &inputs[..]),
        // A known destination is rebuilt as pushes by partial evaluation.
        ("a <_ {~a~} aa /l aa i #l
         10 20 30 xs l xs i~ item [l]
         -1 -2 -3 ys l {~item~} ys 1 l=
         ys result l/ {~result~} >", &inputs[..1]),
    ] {
        fs::write(dir.join("main.s"), source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{source}: {}", String::from_utf8_lossy(&built.stderr));
        for a in inputs {
            for b in rest {
                for c in rest {
                    let input = format!("{a}\n{b}\n{c}\n");
                    fs::write(dir.join("input"), &input).unwrap();
                    let execute = |cmd: &mut Command| {
                        cmd.current_dir(&dir)
                            .stdin(fs::File::open(dir.join("input")).unwrap())
                            .output().unwrap()
                    };
                    let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
                    let actual = execute(&mut Command::new(dir.join("image")));
                    assert!(expected.status.success() && actual.status.success(), "{source}, {input:?}");
                    assert_eq!(actual.stdout, expected.stdout, "{source}, {input:?}");
                }
            }
        }
    }
    for source in [
        transfer.replace("0200 0380", "0200"),
        transfer.replace("0000 0000", "404"),
        transfer.replace("0680", "ZZZZ"),
        transfer.replace("FFFF", "FF"),
    ] {
        fs::write(dir.join("main.s"), &source).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "unsupported"]);
        assert!(!built.status.success(), "{source}");
        assert!(!dir.join("unsupported").exists());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_nested_row_loops_keep_order_and_inherited_cells() {
    let dir = sandbox("row-loops");
    let source = include_str!("../../examples/standalone-row-loops.s");
    let cases = [
        source.to_owned(),
        source.replace("0 0 1 parents", "-1 0 1 parents")
            .replace("3 0 1 1 2 0 0 fields", "3 1 0 2 1 1 2 fields"),
        source.replace("degree~ 2 * =~ cursor#", "6 cursor#")
            .replace("degree~ edge &&&", "3 edge &&&")
            .replace("edges <_", "").replace("{~edges~} overrides /l overrides degree #l", ""),
    ];
    for (case, program) in cases.iter().enumerate() {
        fs::write(dir.join("main.s"), program).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{program}: {}", String::from_utf8_lossy(&built.stderr));
        for states in [0, 1, 2, 3, 4, 9] {
            for edges in [0, 1, 2, 3, 4, 7] {
                let input = format!("{}\n{}\n", "s ".repeat(states), "e ".repeat(edges));
                fs::write(dir.join("input"), &input).unwrap();
                let execute = |cmd: &mut Command| {
                    cmd.current_dir(&dir)
                        .stdin(fs::File::open(dir.join("input")).unwrap())
                        .output().unwrap()
                };
                let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
                let actual = execute(&mut Command::new(dir.join("image")));
                let label = format!("case {case}, states {states}, edges {edges}");
                assert!(expected.status.success() && actual.status.success(), "{label}");
                assert_eq!(actual.stdout, expected.stdout, "{label}");
                if case == 0 {
                    match (states, edges) {
                        (0..=2, _) => assert_eq!(actual.stdout, b"\n 0600 0700 0800"),
                        (3, 0) => assert_eq!(actual.stdout, b"\n 0000 0100 0200"),
                        (3, 3) => assert_eq!(actual.stdout, b"\n 0700 0880 0200"),
                        _ => {}
                    }
                }
            }
        }
    }
    for invalid in [
        source.replace("degree~ 2 *", "degree~ 3 *"),
        source.replace("label [l] cursor:", "label [l]"),
        source.replace("target [l] cursor:", "target [l] cursor;"),
        source.replace("cursor:","cursor: {visible} >"),
        source.replace("rows state~ l=", "rows n~ l="),
        source.replace("0 target@", "degree; 0 target@"),
    ] {
        fs::write(dir.join("main.s"), &invalid).unwrap();
        let built = run(&dir, &["standalone", "main.s", "-o", "unsupported"]);
        assert!(!built.status.success(), "{invalid}");
        assert!(!dir.join("unsupported").exists());
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_sparse_planner_checks_the_graph_before_emitting_rows() {
    let dir = sandbox("walk-plan");
    let built = Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(&dir)
        .env("PATH", "")
        .args(["stages", "--plan", "-o", "."])
        .output()
        .unwrap();
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    let stage = dir.join("walk-plan");
    let bytes = fs::read(&stage).unwrap();
    assert_eq!(&bytes[..4], b"\x7fELF");
    assert_eq!(&bytes[56..58], &[1, 0]);
    let execute = |cmd: &mut Command, input: &str| {
        fs::write(dir.join("input"), input).unwrap();
        cmd.current_dir(&dir)
            .env("PATH", "")
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output().unwrap()
    };
    let mut flags = ["0"; 256];
    flags[97] = "1";
    flags[98] = "1";
    let mask = flags.join(" ");
    let valid = format!("{mask}\n0 3 0 2\n1 0 1 0\n2 97 1 97 2\n0\n1 98 3\n1 97 2");
    fs::write(dir.join("walk-order.s"), include_str!("../../core/src/bend/walk-order.s")).unwrap();
    fs::write(dir.join("walk.s"), include_str!("../../core/src/bend/walk.s")).unwrap();
    let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "walk.s"]), &valid);
    assert!(expected.status.success());
    assert!(expected.stdout.ends_with(b"\n 0080 0100 0080\n 0080 0280 0300\n 0080 0100 0300\n 0080 0280 0300"));
    for input in [&valid, &format!("{valid}\n")] {
        let actual = execute(&mut Command::new(&stage), input);
        assert!(actual.status.success());
        assert_eq!(actual.stdout, expected.stdout);
    }
    // Cross a read boundary and target state zero explicitly. The second
    // occurrence of byte 97 must not replace the first, even for word 0000.
    let rows = "256 ".to_owned() + &"97 0 97 1 ".repeat(128);
    let dense = format!("{mask}\n0 0 1 2\n0 1 0 1\n{}", (rows.trim_end().to_owned()+"\n").repeat(4));
    let actual = execute(&mut Command::new(&stage), &dense);
    assert!(actual.status.success());
    assert!(actual.stdout.ends_with(&b"\n 0000 0000 0000".repeat(4)));

    for invalid in [
        valid.replace("0 3 0 2", "0 3 0 1"),
        valid.replace("0 3 0 2", "0 4 0 2"),
        valid.replace("1 0 1 0\n", "1 0 2 0\n"),
        valid.replace("2 97 1 97 2", "1 97 1 97 2"),
        valid.replace("2 97 1 97 2", "257 97 1 97 2"),
        valid.replace("1 98 3", "1 99 3"),
        valid.replace("1 98 3", "1 256 3"),
        valid.replace("1 98 3", "1 98 4"),
        valid.replace("1 98 3", "1 98 4294967297"),
        valid[..valid.len()-1].to_owned(),
        format!("{}1\n{}0\n", "1 ".repeat(255), "0 ".repeat(2048)),
        format!("{mask}\n{}0\n", "0 ".repeat(32768)),
    ] {
        let bad = execute(&mut Command::new(&stage), &invalid);
        assert_eq!(bad.status.code(), Some(2));
        assert_eq!(bad.stdout, b"\n invalid fallback graph");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn native_refinement_preserves_recursive_classes_and_signed_pairs() {
    let dir = sandbox("walk-refine");
    let build = Command::new(env!("CARGO_BIN_EXE_s3"))
        .env("PATH", "")
        .current_dir(&dir)
        .args(["stages", "--refine", "-o", "."])
        .output().unwrap();
    assert!(build.status.success(), "{}", String::from_utf8_lossy(&build.stderr));
    fs::write(dir.join("walk.s"), include_str!("../../core/src/bend/walk.s")).unwrap();
    let execute = |cmd: &mut Command, input: &str| {
        fs::write(dir.join("input"), input).unwrap();
        cmd.current_dir(&dir)
            .env("PATH", "")
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output().unwrap()
    };
    let stage = dir.join("walk-refine");
    for (input, groups) in [
        // All six pairs hash to zero in walk.s. Reuse the oldest and a middle group.
        ("refine\n1\n0 6 12 18 0 12\n0 0 0 0 0 0\n0\n0\n0\n0\n0\n0\n", vec![0, 1, 2, 3, 0, 2]),
        // Two disjoint cycles are equivalent despite different successor IDs.
        ("refine\n1\n0 0 0 0\n0 0 0 0\n1 \n0 \n3 \n2 \n", vec![0, 0, 0, 0]),
        // A late difference propagates back through the chain.
        ("refine\n1\n0 0 0 1\n0 0 0 0\n1\n2\n3\n3", vec![0, 1, 2, 3]),
        // The two successor columns are ordered. The last row matches row zero.
        ("refine\n2\n0 0 1 0\n0 0 0 0\n0 2\n2 0\n2 2\n3 2\n", vec![0, 1, 2, 0]),
        ("refine\n1\n-2147483648 -2147483648 -2147483648\n2147483647 -1 2147483647\n0\n1\n2\n",
         vec![0, 1, 0]),
    ] {
        let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "walk.s"]), input);
        let actual = execute(&mut Command::new(&stage), input);
        assert!(expected.status.success() && actual.status.success(), "{input}");
        assert_eq!(actual.stdout, expected.stdout, "{input}");
        let ids: Vec<usize> = std::str::from_utf8(&actual.stdout).unwrap()
            .split_whitespace().map(|x| x.parse().unwrap()).collect();
        assert_eq!(ids, groups);
    }
    for input in [
        "wrong\n1\n0\n0\n0", "refine\n0\n0\n0\n0", "refine\n257\n0\n0\n0",
        "refine\n1\n2147483648\n0\n0", "refine\n1\n0\n-2147483649\n0",
        "refine\n1\n0 1\n0\n0\n1", "refine\n1\n0\n0\n1",
        "refine\n2\n0\n0\n0", "refine\n1\n0\n0\n0 0", "refine\n1\n0\n0\n-1",
        &format!("refine\n256\n{}0\n", "0 ".repeat(2048)),
        &format!("refine\n1\n{}0\n", "0 ".repeat(32768)),
    ] {
        let bad = execute(&mut Command::new(&stage), input);
        assert_eq!(bad.status.code(), Some(2));
        assert_eq!(bad.stdout, b"\n invalid fallback graph");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn signed_input_rows_preserve_runtime_lengths_and_loop_order() {
    let dir = sandbox("columns");
    let source = include_str!("../../examples/standalone-columns.s");
    fs::write(dir.join("main.s"), source).unwrap();
    assert!(!run(&dir, &["standalone", "main.s", "-o", "image"]).status.success());
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        let built = run(&dir, &["standalone", "--i32-input", "main.s", "-o", "image"]);
        assert!(built.status.success(), "{src}: {}", String::from_utf8_lossy(&built.stderr));
    };
    let execute = |cmd: &mut Command, data: &[u8]| {
        fs::write(dir.join("input"), data).unwrap();
        cmd.current_dir(&dir)
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output().unwrap()
    };
    let compare = |data: &str| {
        let expected = execute(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]), data.as_bytes());
        let actual = execute(&mut Command::new(dir.join("image")), data.as_bytes());
        assert!(expected.status.success() && actual.status.success());
        assert_eq!(actual.stdout, expected.stdout);
    };
    build(source);
    for data in [
        "\n\n\n",
        "0 1 -1\n5 6 7\n",
        "1 3 -1 0\n-4 7 11 -20\n1 2 3 4 5",
        "0 1 2 0 2 3\n-1 2 3\n4 5 6 7\n",
        "-3 -1 3 -4 1\r\n-2147483648\t2147483647 8 9 0\n1 2 3\n",
        &format!("{}0\u{2003}1\n-7 -9\n4 5", " ".repeat(4094)),
        &format!("0\n{}-2147483648\n3", " ".repeat(4091)),
    ] {
        compare(data);
    }
    for invalid in [
        "01", "-0", "+1", "-", "1.5", "x", "2147483648", "-2147483649", "1 2x",
        &"0 ".repeat(32769),
    ] {
        let result = execute(&mut Command::new(dir.join("image")), format!("0\n{invalid}\n0").as_bytes());
        assert_eq!(result.status.code(), Some(2));
        assert!(result.stdout.is_empty());
    }
    let max = format!("-1\n7\n{}", "0 ".repeat(32768));
    let result = execute(&mut Command::new(dir.join("image")), max.as_bytes());
    assert!(result.status.success());
    assert_eq!(result.stdout, format!("\n {}7", "0 ".repeat(32767)).as_bytes());

    // The outer loop reads parent IDs. Its inner loop reads the edge pairs
    // in reverse, so the first override for each label wins.
    let nested = include_str!("../../examples/standalone-row-loops.s")
        .replace("edges <_", "edges <_ links <_ pairs <_")
        .replace("0 0 1 parents l", "{~links~} parents /l")
        .replace("3 0 1 1 2 0 0 fields l", "{~pairs~} fields /l");
    build(&nested);
    for data in [
        "0 0 0\n0 0 0\n0 0 1\n3 0 1 1 2 0 0\n",
        "0 0 0\n0 0\n-1 0 1\n2 2 0 1 1\n",
        "0 0 0\n\n0 0 1\n\n",
    ] {
        compare(data);
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn streaming_rows_resume_at_the_next_unread_byte() {
    let dir = sandbox("streaming-rows");
    let source = include_str!("../../examples/standalone-successors.s");
    let build = |src: &str| {
        fs::write(dir.join("main.s"), src).unwrap();
        run(&dir, &["standalone", "--i32-input", "main.s", "-o", "image"])
    };
    let execute = |cmd: &mut Command, data: &[u8]| {
        fs::write(dir.join("input"), data).unwrap();
        cmd.current_dir(&dir)
            .stdin(fs::File::open(dir.join("input")).unwrap())
            .output().unwrap()
    };
    let native = |data: &[u8]| execute(&mut Command::new(dir.join("image")), data);
    let compare = |data: &str| {
        let expected = execute(
            Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]),
            data.as_bytes(),
        );
        let actual = native(data.as_bytes());
        assert!(expected.status.success() && actual.status.success());
        assert_eq!(actual.stdout, expected.stdout);
        actual.stdout
    };
    let built = build(source);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    assert!(!run(&dir, &["standalone", "main.s", "-o", "plain"]).status.success());
    assert_eq!(compare("\nignored\n"), b"\n ");
    assert_eq!(compare("0 1 -1 2\n4 3\n6 5\n7\n0\nignored"), b"\n 4 5 7 -1");
    assert_eq!(compare("1 -1 0 0\r\n8 7\r\n\n-9"), b"\n 7 -1 -9 -1");
    for pad in 4080..4097 {
        compare(&format!("0 1 0\n{}-2147483648\n1\u{2003}2147483647\n9", " ".repeat(pad)));
    }
    let large = format!("-1 0\n{}-17\n123\n", "0 ".repeat(32767));
    assert_eq!(native(large.as_bytes()).stdout, b"\n -17 123");
    for data in [
        b"0 0\n1\n2147483648".as_slice(),
        b"0 0\n1\n-",
        b"0 0\n1\n\xff",
        format!("0 0\n1\n{}", "0 ".repeat(32769)).as_bytes(),
    ] {
        let result = native(data);
        assert_eq!(result.status.code(), Some(2));
        assert!(result.stdout.is_empty());
    }

    // Every state gets its own edge list. The inherited cells must
    // survive both the refill and the inner loop's reverse cursor.
    let nested = include_str!("../../examples/standalone-row-loops.s")
        .replace("3 0 1 1 2 0 0 fields l", "")
        .replace("{ n~ state#", "{ line <_ {~line~} fields /l n~ state#");
    let built = build(&nested);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    assert_eq!(compare("1 2 3\n1\n1 0 0\n1 1 1\n1 2 2\n"), b"\n 0680 0700 0880");
    compare("1 2 3\n1 2\n2 0 0 0 1\n2 1 1 1 0\n2 2 2 2 0\n");

    for invalid in [
        source.replace("line <_", "other <_ line <_"),
        source.replace("visit &&&", "visit &&& later <_"),
        source.replace("choices <_", "a <_ b <_ c <_ d <_ e <_ f <_ g <_ choices <_"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn retained_input_rows_preserve_order_width_and_failure() {
    let dir = sandbox("retained");
    let src = include_str!("../../examples/standalone-graph.s");
    let walk = include_str!("../../core/src/bend/walk.s");
    let reader = walk.split("{ r_line <_").nth(1).unwrap().split("} readrow$").next().unwrap();
    assert!(src.contains(&format!("{{ r_line <_{reader}}} readrow$")));
    let build = |text: &str| {
        fs::write(dir.join("main.s"), text).unwrap();
        run(&dir, &["standalone", "--i32-input", "main.s", "-o", "image"])
    };
    let built = build(src);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    let compare = |input: &str| {
        fs::write(dir.join("in"), input).unwrap();
        let exec = |cmd: &mut Command| {
            cmd.current_dir(&dir)
                .stdin(fs::File::open(dir.join("in")).unwrap())
                .output().unwrap()
        };
        let expected = exec(Command::new(env!("CARGO_BIN_EXE_s3")).args(["run", "main.s"]));
        let actual = exec(&mut Command::new(dir.join("image")));
        assert_eq!(actual.status.code(), expected.status.code());
        assert_eq!(actual.stdout, expected.stdout);
        actual
    };
    assert_eq!(compare("2 -2 0\n1 1 2\n1 2 3\n4 5 6\n7 8 9\n").stdout, b"\n 8 5 3");
    compare("\n\n");
    compare("1 1 9 -1\n-1 3 0 2\n1 2 3\n4 5 6\n7 8 9\n10 11 12");
    compare("0\n1 0\n1 2 3\n4 5 6\n");
    for row in ["", "1", "1 2", "1 2 3 4"] {
        let failure = compare(&format!("0 1\n0 1\n1 2 3\n{row}\n"));
        assert_eq!(failure.status.code(), Some(2));
        assert_eq!(failure.stdout, b"\n invalid fallback graph");
    }
    let other = src.replace("invalid fallback graph", "wrong width").replace("2 <--", "7 <--");
    assert!(build(&other).status.success());
    assert_eq!(compare("0\n0\n1 2").status.code(), Some(7));
    for invalid in [
        src.replace("3 width#", "257 width#"),
        src.replace("width~ ==", "width~ <<"),
        src.replace("{~r_line~} graph l", "{different} graph l"),
        src.replace("{0 0 0} line@", "{0 0} line@"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn runtime_width_uses_checked_stride_and_empty_row_fallback() {
    let dir = sandbox("runtime-width");
    let src = include_str!("../../examples/standalone-width.s");
    let build = |text: &str| {
        fs::write(dir.join("main.s"), text).unwrap();
        run(&dir, &["standalone", "--i32-input", "main.s", "-o", "image"])
    };
    let built = build(src);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    for (data, code, answer) in [
        ("1\n-1 -2\n0 -1\n-8\n9", 0, "\n 9 -8"),
        ("3\n2 -2 0\n1 1 2\n1 2 3\n4 5 6\n7 8 9", 0, "\n 8 5 3"),
        ("2\n3 -4 0\n0 -1 2\n1 2\n3 4\n5 6", 0, "\n -1 -1 -1"),
        ("2\n0\n1\n1", 2, "\n invalid fallback graph"),
        ("257\n0\n0\n", 2, ""),
        ("0\n0\n0\n", 2, ""),
        ("-1\n0\n0\n", 2, ""),
    ] {
        fs::write(dir.join("in"), data).unwrap();
        let out = Command::new(dir.join("image"))
            .stdin(fs::File::open(dir.join("in")).unwrap()).output().unwrap();
        assert_eq!(out.status.code(), Some(code), "{data}");
        assert_eq!(out.stdout, answer.as_bytes(), "{data}");
    }
    assert!(!build(&src.replace("{} line@", "{1 2} line@")).status.success());
    assert!(!build(&src.replace("width~ ==", "width~ 2 * =~ ==")).status.success());
    fs::remove_dir_all(dir).unwrap();
}

#[cfg(all(target_arch = "x86_64", target_os = "linux"))]
#[test]
fn retained_input_rows_seed_independent_lists_and_scatter() {
    let dir = sandbox("retained-heads");
    let src = include_str!("../../examples/standalone-heads.s");
    let build = |text: &str| {
        fs::write(dir.join("main.s"), text).unwrap();
        run(&dir, &["standalone", "--i32-input", "main.s", "-o", "image"])
    };
    let compare = |data: &str, code: i32, expected: &str| {
        fs::write(dir.join("in"), data).unwrap();
        let mut machine = Command::new(env!("CARGO_BIN_EXE_s3"));
        machine.args(["run", "main.s"]);
        for cmd in [&mut machine, &mut Command::new(dir.join("image"))] {
            let out = cmd.current_dir(&dir)
                .stdin(fs::File::open(dir.join("in")).unwrap()).output().unwrap();
            assert_eq!(out.status.code(), Some(code), "{data} {out:?}");
            assert_eq!(out.stdout, expected.as_bytes(), "{data}");
        }
    };
    let repeated = "2\n0 1 0 1\n1 3\n0 1\n3 2\n0 1\n";
    let built = build(src);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare(repeated, 0, "\n -1 3 -1 2");
    compare("1\n0\n0\n", 0, "\n 0");
    compare("2\n0 1\n0 1\n1\n", 2, "\n invalid fallback graph");

    let fixed = src.replace("widthline <_ {~widthline~} width#", "2 width#")
        .replace("{} line@", "{0 0} line@")
        .replace("-1 emptyheads", "-17 emptyheads");
    let built = build(&fixed);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare(&repeated[2..], 0, "\n -17 3 -17 2");

    // Read the original after mutating its copy. Each must keep its own storage.
    let snapshot = src.replace("heads packed", "0 old@ emptyheads 1 old [l] {~old~} heads 0 l=\nheads packed");
    let built = build(&snapshot);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare(repeated, 0, "\n -1 3 -1 2");
    for invalid in [
        src.replace("count~ readrow", "9 emptyheads l\ncount~ readrow"),
        src.replace("n~ identity", "n~ 1 + =~ identity"),
        src.replace("-1 emptyheads", "width~ emptyheads"),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let chains = include_str!("../../examples/standalone-chains.s");
    let built = build(chains);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare(repeated, 0, "\n -1 0 -1 1");
    compare("1\n0 0 0 0\n0\n0\n0\n0\n", 0, "\n -1 0 1 2");
    compare("1\n0 0 0\n1\n2\n0\n", 0, "\n -1 -1 -1");
    compare("2\n0 1\n0 1\n1\n", 2, "\n invalid fallback graph");
    // Reading the destination after the save needs a distinct version.
    let dependent = chains.replace("{~state~} heads", "siblings n~ state [l] {~state~} heads");
    assert!(!build(&dependent).status.success());
    let links = include_str!("../../examples/standalone-links.s");
    let built = build(links);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare(repeated, 0, "\n 1 1 -1 1");
    compare("1\n0 0 0 0\n0\n0\n0\n0\n", 0, "\n 2 2 2 2");
    compare("1\n0 0 0\n1\n2\n0\n", 0, "\n -1 -1 -1");
    let probe = include_str!("../../examples/standalone-probe.s");
    let built = build(probe);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare("2\n7 8 9 8\n0 1 0 1\n1 3\n0 1\n3 2\n0 1\n", 0, "\n -1 3 2 3");
    compare("1\n-7 0 -7 0\n0 0 0 0\n1\n1\n1\n1\n", 0, "\n 2 3 2 3");
    let effect = probe.replace("{~latest~} found@? //", "announce.? //")
        .replace("columns answers lcopy", "{ {selected} > } announce$ columns answers lcopy");
    assert!(!build(&effect).status.success());
    let groups = include_str!("../../examples/standalone-groups.s");
    let walk = include_str!("../../core/src/bend/walk.s");
    let body = walk.split("{ probe~ 0 << <-?").nth(1).unwrap().split("} lookupgroup$").next().unwrap();
    assert!(groups.contains(&format!("{{ probe~ 0 << <-?{body}}} lookupgroup$")));
    let built = build(groups);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare("1\n5 6 7 8\n5 6 8 9\n0 0 0 0\n0\n0\n0\n0\n", 0, "\n 0 1 3 -1");
    compare("1\n5 6 5 8\n5 5 8 6\n0 0 0 0\n0\n0\n0\n0\n", 0, "\n 2 2 3 1");
    compare("1\n7\n0 7\n0 0\n0\n0\n", 0, "\n 1 0");
    for invalid in [
        groups.replace("-1 emptyheads", "0 emptyheads"),
        groups.replace("identity n~ state", "identity 0 state"),
        groups.replace("r_siblings n~ l=", "r_siblings 0 l="),
        groups.replace("heads {~target~} previous", "heads 0 previous"),
        groups.replace("probe~ 0 <<", "probe~ 1 <<"),
        groups.replace("lookupgroup..", "{effect} > lookupgroup.."),
    ] {
        assert!(!build(&invalid).status.success(), "{invalid}");
    }
    let signatures = include_str!("../../examples/standalone-signatures.s");
    let built = build(signatures);
    assert!(built.status.success(), "{}", String::from_utf8_lossy(&built.stderr));
    compare("2\n0 1 2 3\n0 0 0 0\n0 -1\n0 -2\n0 -1\n0 -3\n", 0, "\n 2 1 2 3");
    compare("3\n-1 0 2 1\n0 0 0 0\n0 1 2\n0 2 1\n0 1 2\n0 1 3\n", 0, "\n 3 2 2 1");
    compare("2\n0 1 5\n0 0 0\n-1 -2\n-1 -3\n-1 -2\n", 0, "\n 2 1 -1");
    compare("2\n0\n0\n1\n", 2, "\n invalid fallback graph");
    for bad in [
        signatures.replace("{} key@", "{0 0} key@"),
        signatures.replace("identity n~ state", "identity 0 state"),
        signatures.replace("lookupgroup..", "{effect} > lookupgroup.."),
    ] {
        assert!(!build(&bad).status.success());
    }
    fs::remove_dir_all(dir).unwrap();
}

// Run as an integration test in a disposable copy of FlatsDB with feature s.
use flats::sq::{Cell, Query, run};
use flats::store::Db;

fn query(text: &str, write: bool, dry: bool) -> Query<'_> {
    Query {
        text,
        args: &[],
        write,
        dry,
        space: "recovery",
        allow: &|_, _| true,
        limits: Default::default(),
        depth: 0,
    }
}

#[test]
fn committed_names_and_values_survive_a_dry_run_and_reopen() {
    let dir = std::env::temp_dir().join(format!("slang-reopen-{}", std::process::id()));
    std::fs::create_dir(&dir).unwrap();
    let path = dir.join("fixture.flats");
    {
        let db = Db::open(&path).unwrap();
        let seed = query("7 ^seen#\np/a alpha db_put", true, false);
        assert!(run(&db, &seed).unwrap().committed);
        let change = query("9 ^seen#\np/a beta db_put\np/a db_get emit", true, true);
        let preview = run(&db, &change).unwrap();
        assert!(!preview.committed);
        assert_eq!(preview.rows, vec![vec![Cell::Text("beta".into())]]);
    }
    {
        let db = Db::open(&path).unwrap();
        let read = query("^seen~ emit\np/a db_get emit", false, false);
        assert_eq!(
            run(&db, &read).unwrap().rows,
            vec![vec![Cell::Num(7.0)], vec![Cell::Text("alpha".into())]]
        );
    }
    std::fs::remove_dir_all(dir).unwrap();
}

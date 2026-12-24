#![cfg(test)]
use std::collections::HashMap;

#[derive(Clone, Copy, Debug, PartialEq)]
enum Status {
    Ok,
    Declined,
    Conflict,
}

struct Ledger {
    balance: u16,
    seen: HashMap<u8, (u16, Status)>,
}

impl Ledger {
    fn debit(&mut self, id: u8, amount: u16) -> Status {
        if let Some(&(original, result)) = self.seen.get(&id) {
            return if original == amount {
                result
            } else {
                Status::Conflict
            };
        }
        let result = if self.balance >= amount {
            self.balance -= amount;
            Status::Ok
        } else {
            Status::Declined
        };
        self.seen.insert(id, (amount, result));
        result
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn check(ops: &[(u8, u16)]) {
        let mut actual = Ledger {
            balance: 100,
            seen: HashMap::new(),
        };
        // Independent append-only model. Derive balance from accepted entries.
        let mut history: Vec<(u8, u16, Status)> = vec![];
        let spent = |log: &[(u8, u16, Status)]| {
            log.iter()
                .filter(|e| e.2 == Status::Ok)
                .map(|e| e.1)
                .sum::<u16>()
        };
        for &(id, n) in ops {
            let expected = match history.iter().find(|e| e.0 == id) {
                Some(e) if e.1 != n => Status::Conflict,
                Some(e) => e.2,
                None => {
                    let s = if spent(&history) + n > 100 {
                        Status::Declined
                    } else {
                        Status::Ok
                    };
                    history.push((id, n, s));
                    s
                }
            };
            assert_eq!(actual.debit(id, n), expected, "status");
            assert_eq!(actual.balance, 100 - spent(&history), "balance");
        }
    }

    #[test]
    fn example() {
        check(&[(1, 40)]);
    }
    #[test]
    fn equal_amounts_distinct_ids() {
        check(&[(1, 40), (2, 40), (1, 40)]);
    }
    proptest! {
        #![proptest_config(ProptestConfig { cases: 256, failure_persistence: None, ..ProptestConfig::default() })]
        #[test]
        fn sequences(ops in prop::collection::vec((0u8..5,prop_oneof![Just(40u16),Just(100),1u16..130]),1..32)) {
            check(&ops);
        }
    }
}

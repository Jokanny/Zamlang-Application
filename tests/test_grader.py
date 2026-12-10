from app.grader import grade, normalise


def test_ignores_case_punctuation_and_spaces():
    assert grade("  muli SHANI?? ", ["Muli shani"]).correct


def test_any_accepted_answer_counts_and_first_is_shown():
    result = grade("I'm fine", ["I am fine", "I'm fine"])
    assert result.correct and not result.typo
    assert result.expected == "I am fine"


def test_small_typo_in_long_answer_is_accepted_but_flagged():
    result = grade("Mwapolen", ["Mwapoleni"])
    assert result.correct and result.typo


def test_short_answers_must_be_exact():
    # "Ee" (yes) vs "Awe" (no): one letter matters.
    assert not grade("e", ["Ee"]).correct
    assert not grade("aw", ["Awe"]).correct


def test_wrong_answer_is_rejected():
    assert not grade("Natotela", ["Mwapoleni"]).correct


def test_empty_answer_is_rejected():
    assert not grade("   ", ["Ee"]).correct


def test_spelling_folds_treat_variants_as_equal():
    folds = [("ch", "c")]
    assert grade("Ishina lyandi ni Canda", ["Ishina lyandi ni Chanda"], folds).correct
    assert normalise("Chanda", folds) == normalise("Canda", folds)


def test_typos_can_be_disabled():
    assert not grade("Mwapolen", ["Mwapoleni"], allow_typos=False).correct

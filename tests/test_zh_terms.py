"""Tests for scripts/zh-terms.py: the Chinese term list and the reviewer's form."""

import copy
import importlib.util
import json
import re
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
_spec = importlib.util.spec_from_file_location("zh_terms", REPO_ROOT / "scripts" / "zh-terms.py")
zh = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(zh)


def term(**changes):
    row = dict.fromkeys(zh.COLUMNS, "")
    row.update(group="open", term_en="control chart", aliases="control charts",
               zh_suggested="控制图", alternatives="管制图", source="published",
               source_detail="chapter 8", example="Use a control chart.",
               example_file="content/days/day-02/04-our-first-control-chart.qmd")
    row.update(changes)
    return row


QUESTIONS = {
    "version": 1,
    "passages": [{"id": "story", "title_zh": "故事", "title_en": "Story", "source_en": "Once.",
                  "options": {"A": {"style": "close", "zh": "甲"}, "B": {"style": "natural", "zh": "乙"}}}],
    "style": [{"id": "address", "question_zh": "？", "question_en": "?",
               "options": [{"id": "ni", "zh": "你", "en": ""}, {"id": "nin", "zh": "您", "en": ""}]}],
}


def answers(**changes):
    full = {"version": 1, "terms": {"control chart": {"zh": "控制图", "note": ""}},
            "passages": {"story": {"choice": "B", "note": "更自然"}},
            "style": {"address": {"choice": "ni", "note": ""}}, "comment": ""}
    full.update(changes)
    return full


class CheckTerms(unittest.TestCase):
    def assertProblem(self, rows, text, draft=False):
        problems = zh.check_terms(rows, draft=draft)
        self.assertTrue(any(text in problem for problem in problems), problems)

    def test_a_decided_row_passes(self):
        self.assertEqual(zh.check_terms([term(decision="agree", approved_zh="控制图")]), [])
        self.assertEqual(zh.check_terms([term(decision="change", approved_zh="管制图")]), [])

    def test_a_missing_decision_fails_except_in_draft(self):
        self.assertProblem([term()], "no decision yet")
        self.assertEqual(zh.check_terms([term()], draft=True), [])

    def test_row_limit(self):
        rows = [term(term_en=f"term {i}", example=f"A term {i}.") for i in range(81)]
        self.assertProblem(rows, "limit is 80", draft=True)
        self.assertEqual(zh.check_terms(rows[:80], draft=True), [])

    def test_an_empty_list_fails(self):
        self.assertProblem([], "empty")

    def test_source_is_required_and_known(self):
        self.assertProblem([term(source="")], "source is empty", draft=True)
        self.assertProblem([term(source="a friend")], "source should be one of", draft=True)

    def test_other_bad_rows(self):
        self.assertProblem([term(), term(term_en="Control Chart")], "listed twice", draft=True)
        self.assertProblem([term(alternatives="控制图")], "also listed", draft=True)
        self.assertProblem([term(example="Use a histogram.")], "doesn't contain", draft=True)
        self.assertProblem([term(decision="yes", approved_zh="控制图")], "should be 'agree' or 'change'")
        self.assertProblem([term(decision="agree")], "no approved term")
        self.assertProblem([term(approved_zh="控制图")], "no decision", draft=True)
        self.assertProblem([term(decision="agree", approved_zh="管制图")], "the suggestion was")

    def test_hyphens_spaces_and_case_match_but_part_words_do_not(self):
        self.assertTrue(zh.mentions("a Common-Cause problem", "common cause"))
        self.assertFalse(zh.mentions("ecosystems", "system"))


class BuildForm(unittest.TestCase):
    def test_the_form_holds_the_data_but_not_the_passage_styles(self):
        rows = [term(note_en="Ends </script> early?")]
        page = zh.build_form(rows, QUESTIONS, f"<script>const DATA = {zh.PLACEHOLDER};</script>")
        self.assertEqual(page.count("</script>"), 1)
        data = json.loads(re.search(r"const DATA = (.*);</script>", page).group(1))
        self.assertEqual(data["terms"][0]["note_en"], "Ends </script> early?")
        self.assertEqual(data["passages"][0]["options"], {"A": "甲", "B": "乙"})

    def test_a_template_without_the_placeholder_is_refused(self):
        with self.assertRaises(zh.ReviewError):
            zh.build_form([term()], QUESTIONS, "<html></html>")


class ApplyAnswers(unittest.TestCase):
    def test_answers_are_recorded(self):
        rows, record, unsettled = zh.apply_answers([term()], QUESTIONS, answers())
        self.assertEqual((rows[0]["decision"], rows[0]["approved_zh"]), ("agree", "控制图"))
        self.assertEqual(record["passages"]["story"], {"choice": "B", "note": "更自然", "style": "natural"})
        self.assertEqual(record["style"]["address"]["choice"], "ni")
        self.assertEqual(unsettled, [])

    def test_a_different_term_is_a_change_and_passes_the_check(self):
        given = answers(terms={"control chart": {"zh": " 管控图 ", "note": "更常用"}})
        rows, _, _ = zh.apply_answers([term()], QUESTIONS, given)
        self.assertEqual((rows[0]["decision"], rows[0]["approved_zh"]), ("change", "管控图"))
        self.assertEqual(rows[0]["reviewer_notes"], "更常用")
        self.assertEqual(zh.check_terms(rows), [])

    def test_unsure_and_unanswered_stay_open_and_are_listed(self):
        given = answers(terms={"control chart": {"unsure": True, "note": "?"}}, passages={}, style={})
        rows, _, unsettled = zh.apply_answers([term()], QUESTIONS, given)
        self.assertEqual(rows[0]["decision"], "")
        self.assertEqual(unsettled, ["control chart: unsure", "story: no answer", "address: no answer"])

    def test_a_second_partial_round_keeps_the_first(self):
        rows, record, _ = zh.apply_answers([term()], QUESTIONS, answers(comment="谢谢"))
        partial = {"version": 1, "style": {"address": {"choice": "nin"}}}
        rows, record, unsettled = zh.apply_answers(rows, QUESTIONS, partial, record)
        self.assertEqual((rows[0]["decision"], rows[0]["approved_zh"]), ("agree", "控制图"))
        self.assertEqual(record["passages"]["story"], {"choice": "B", "note": "更自然", "style": "natural"})
        self.assertEqual(record["style"]["address"]["choice"], "nin")
        self.assertEqual(record["comment"], "谢谢")
        self.assertEqual(unsettled, [])

    def test_a_later_unsure_reopens_a_term(self):
        rows, _, _ = zh.apply_answers([term()], QUESTIONS, answers())
        given = answers(terms={"control chart": {"unsure": True}})
        rows, _, unsettled = zh.apply_answers(rows, QUESTIONS, given)
        self.assertEqual((rows[0]["decision"], rows[0]["approved_zh"]), ("", ""))
        self.assertEqual(unsettled, ["control chart: unsure"])

    def test_answers_that_do_not_fit_the_form_are_refused(self):
        for bad in (answers(version=2), answers(terms={"funnel": {"zh": "漏斗"}}),
                    answers(style={"adress": {"choice": "ni"}}),
                    answers(passages={"story": {"choice": "C"}})):
            with self.subTest(bad=bad), self.assertRaises(zh.ReviewError):
                zh.apply_answers([term()], QUESTIONS, copy.deepcopy(bad))


class RealFiles(unittest.TestCase):
    """The committed list. Decisions may still be missing: that's the reviewer's part."""

    def test_the_term_list_is_sound(self):
        self.assertEqual(zh.check_terms(zh.read_terms(), draft=True), [])

    def test_the_form_builds(self):
        questions = json.loads(zh.QUESTIONS.read_text(encoding="utf-8"))
        page = zh.build_form(zh.read_terms(), questions, zh.TEMPLATE.read_text(encoding="utf-8"))
        self.assertNotIn(zh.PLACEHOLDER, page)

    def test_each_passage_offers_both_styles(self):
        questions = json.loads(zh.QUESTIONS.read_text(encoding="utf-8"))
        self.assertEqual(len(questions["passages"]), 3)
        for passage in questions["passages"]:
            styles = sorted(option["style"] for option in passage["options"].values())
            self.assertEqual(styles, ["close", "natural"], passage["id"])


if __name__ == "__main__":
    unittest.main()

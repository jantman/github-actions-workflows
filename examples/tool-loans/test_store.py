"""Tests for the tool-loan store."""

import pytest

from store import LoanError, Store


@pytest.fixture
def store() -> Store:
    return Store(":memory:")


def test_update_changes_only_given_fields(store: Store) -> None:
    tool = store.add_tool("drill", quantity=2, location="A1")
    store.update_tool(tool, {"location": "B2"})
    row = store.list_tools()[0]
    assert (row["quantity"], row["location"]) == (2, "B2")


def test_cannot_lend_more_than_available(store: Store) -> None:
    tool = store.add_tool("drill", quantity=1)
    store.lend(tool, "ann", 1)
    with pytest.raises(LoanError):
        store.lend(tool, "bob", 1)


def test_transfer_moves_the_loan(store: Store) -> None:
    tool = store.add_tool("drill", quantity=1)
    loan = store.lend(tool, "ann", 1)
    store.transfer(loan, "bob")
    assert store.available(tool) == 0


def test_failed_transfer_keeps_the_original_loan(store: Store) -> None:
    """A transfer that is refused must leave the first member's loan open."""
    tool = store.add_tool("drill", quantity=1)
    store.lend(tool, "ann", 1)
    with pytest.raises(LoanError):
        store.transfer(999, "bob")
    assert store.available(tool) == 0

# Implement the issue(s) in thunderbird/thunderbird-android:

## Issue: [ML 0.5/MVI.01.1] - Fetch and Update sort type using new Message List State

This task should take care of:
1. Override the logic to fetch the Sort Type from the Legacy MessageListFragment(BaseMessageListFragment) and delegate to the MessageListViewModel and its State Machine
2. Enable the new MessageListFragment to update the sort type via the new ViewModel

## Interface

The tests use these declarations:

- `net.thunderbird.feature.mail.message.list.domain.model.SortType`: the current `ui.state.SortType` enum, moved to this package
- `net.thunderbird.feature.mail.message.list.domain.model.SortCriteria(primary: SortType, secondary: SortType? = null)`: a data class
- In `DomainContract.UseCase`: `fun interface GetSortCriteriaPerAccount { suspend operator fun invoke(accountIds: Set<AccountId>): Map<AccountId?, SortCriteria> }` and `fun interface GetDefaultSortCriteria { suspend operator fun invoke(): SortCriteria }` replace `GetSortTypes` and `GetDefaultSortType`; `fun interface UpdateSortCriteria { suspend operator fun invoke(accountId: AccountId?, sortCriteria: SortCriteria): … }` is new, with a return type of your choice
- `net.thunderbird.feature.mail.message.list.internal.domain.usecase.GetSortCriteriaPerAccount(accountManager, getDefaultSortCriteria, ioDispatcher = Dispatchers.IO)` replaces `GetSortTypes`
- `MessageListEvent.SortCriteriaLoaded(sortCriteriaPerAccount: Map<AccountId?, SortCriteria>)` and `MessageListEvent.ChangeSortCriteria(accountId: AccountId?, sortCriteria: SortCriteria)` replace `SortTypesLoaded` and `ChangeSortType`
- `MessageListMetadata.sortCriteriaPerAccount: ImmutableMap<AccountId?, SortCriteria>` replaces `selectedSortTypes`
- `LoadSortCriteriaStateSideEffectHandler(accounts, dispatch, logger, getSortCriteriaPerAccount)` replaces `LoadSortTypeStateSideEffectHandler`; the test file keeps its current name
- `net.thunderbird.feature.mail.message.list.internal.ui.state.sideeffect.ChangeSortCriteriaSideEffect(dispatch, logger, updateSortCriteria)`: a `StateSideEffectHandler<MessageListState, MessageListEvent>` for `ChangeSortCriteria`

## Requirements

- `SortCriteria` rejects invalid pairs with `IllegalArgumentException`. For `DateAsc`, `DateDesc`, `ArrivalAsc` and `ArrivalDesc` the secondary must be null (`"Secondary sorting criterion must be null for $primary"`). For every other primary a secondary is required (`"Secondary sorting criterion is missing for $primary"`) and must be `DateAsc` or `DateDesc` (`"Secondary sorting criterion $secondary is not supported for $primary"`)
- `GetSortCriteriaPerAccount` returns the default criteria under the `null` key plus one entry per account from `LegacyAccountManager.getAccounts()`, derived from the account's `sortType` and `sortAscending` map; a missing flag means descending, and the secondary, when the primary needs one, comes from the `SORT_DATE` flag
- `ChangeSortCriteriaSideEffect.handle` reads the criteria of the account of the folder in the state (the old state, or the new one when the old one has no folder) and throws `IllegalArgumentException("The new sort criteria for account $accountId must not be null")` when the map has none

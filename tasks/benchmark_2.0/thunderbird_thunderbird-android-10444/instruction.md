# Implement the issue(s) in thunderbird/thunderbird-android:

## Issue: [ML 0.5/MVI.01.1] - Fetch and Update sort type using new Message List State

This task should take care of:
1. Override the logic to fetch the Sort Type from the Legacy MessageListFragment(BaseMessageListFragment) and delegate to the MessageListViewModel and its State Machine
2. Enable the new MessageListFragment to update the sort type via the new ViewModel

## Interface

The tests use these declarations:

- `net.thunderbird.feature.mail.message.list.domain.model.SortType`: the current `ui.state.SortType` enum, moved to this package
- `net.thunderbird.feature.mail.message.list.domain.model.SortCriteria(primary: SortType, secondary: SortType? = null)`: a data class
- In `DomainContract.UseCase`: `fun interface GetSortCriteriaPerAccount { suspend operator fun invoke(accountIds: Set<AccountId>): Map<AccountId?, SortCriteria> }`
- In `DomainContract.UseCase`: `fun interface GetDefaultSortCriteria { suspend operator fun invoke(): SortCriteria }`
- In `DomainContract.UseCase`: `fun interface UpdateSortCriteria { suspend operator fun invoke(accountId: AccountId?, sortCriteria: SortCriteria): … }`, return type of your choice
- `net.thunderbird.feature.mail.message.list.internal.domain.usecase.GetSortCriteriaPerAccount(accountManager, getDefaultSortCriteria, ioDispatcher = Dispatchers.IO)`
- `MessageListEvent.SortCriteriaLoaded(sortCriteriaPerAccount: Map<AccountId?, SortCriteria>)` and `MessageListEvent.ChangeSortCriteria(accountId: AccountId?, sortCriteria: SortCriteria)`
- `MessageListMetadata.sortCriteriaPerAccount: ImmutableMap<AccountId?, SortCriteria>`
- `LoadSortCriteriaStateSideEffectHandler(accounts, dispatch, logger, getSortCriteriaPerAccount)`; the existing test file keeps its name
- `net.thunderbird.feature.mail.message.list.internal.ui.state.sideeffect.ChangeSortCriteriaSideEffect(dispatch, logger, updateSortCriteria)`: a `StateSideEffectHandler<MessageListState, MessageListEvent>`

## Requirements

- `SortCriteria` throws `IllegalArgumentException`: `"Secondary sorting criterion must be null for $primary"` when `DateAsc`, `DateDesc`, `ArrivalAsc` or `ArrivalDesc` has a secondary; `"Secondary sorting criterion is missing for $primary"` when any other primary has none; `"Secondary sorting criterion $secondary is not supported for $primary"` when it is not `DateAsc` or `DateDesc`
- In `GetSortCriteriaPerAccount`, an account's secondary comes from its `SORT_DATE` ascending flag
- `ChangeSortCriteriaSideEffect.handle` throws `IllegalArgumentException("The new sort criteria for account $accountId must not be null")` when the state's folder account has no criteria

# Implement the issue(s) in thunderbird/thunderbird-android:

## Issue: [ML 0.5/MVI.01.1] - Fetch and Update sort type using new Message List State

This task should take care of:
1. Override the logic to fetch the Sort Type from the Legacy MessageListFragment(BaseMessageListFragment) and delegate to the MessageListViewModel and its State Machine
2. Enable the new MessageListFragment to update the sort type via the new ViewModel

## Interface

The tests use these declarations:

- `net.thunderbird.feature.mail.message.list.domain.model.SortType`: an enum with the same entries as the current `net.thunderbird.feature.mail.message.list.ui.state.SortType` (`DateAsc`, `DateDesc`, `ArrivalAsc`, `ArrivalDesc`, `SubjectAsc`, `SubjectDesc`, `SenderAsc`, `SenderDesc`, `FlaggedAsc`, `FlaggedDesc`, `UnreadAsc`, `UnreadDesc`, `AttachmentAsc`, `AttachmentDesc`), which it replaces
- `net.thunderbird.feature.mail.message.list.domain.model.SortCriteria(primary: SortType, secondary: SortType? = null)`: a data class with a companion holding `DateSortTypeOnly: Set<SortType>` (`DateAsc`, `DateDesc`) and `SecondaryNotRequiredForSortTypes: Set<SortType>` (`DateSortTypeOnly` plus `ArrivalAsc`, `ArrivalDesc`)
- In `net.thunderbird.feature.mail.message.list.domain.DomainContract.UseCase`:
  - `fun interface GetSortCriteriaPerAccount { suspend operator fun invoke(accountIds: Set<AccountId>): Map<AccountId?, SortCriteria> }` replaces `GetSortTypes`
  - `fun interface GetDefaultSortCriteria { suspend operator fun invoke(): SortCriteria }` replaces `GetDefaultSortType`
  - `fun interface UpdateSortCriteria { suspend operator fun invoke(accountId: AccountId?, sortCriteria: SortCriteria): Outcome<UpdateSortCriteriaOutcome.Success, UpdateSortCriteriaOutcome.Error> }`, with `sealed interface UpdateSortCriteriaOutcome { data object Success; sealed interface Error { data class AccountNotFound(val accountId: AccountId) } }` in the same file
- `net.thunderbird.feature.mail.message.list.internal.domain.usecase.GetSortCriteriaPerAccount(accountManager: LegacyAccountManager, getDefaultSortCriteria: DomainContract.UseCase.GetDefaultSortCriteria, ioDispatcher: CoroutineDispatcher = Dispatchers.IO)` replaces `GetSortTypes`
- In `net.thunderbird.feature.mail.message.list.ui.event.MessageListEvent`: `data class SortCriteriaLoaded(val sortCriteriaPerAccount: Map<AccountId?, SortCriteria>) : SystemEvent` replaces `SortTypesLoaded`, and `data class ChangeSortCriteria(val accountId: AccountId?, val sortCriteria: SortCriteria) : UserEvent` replaces `ChangeSortType`
- `net.thunderbird.feature.mail.message.list.ui.state.MessageListMetadata.sortCriteriaPerAccount: ImmutableMap<AccountId?, SortCriteria>` replaces `selectedSortTypes`
- `net.thunderbird.feature.mail.message.list.internal.ui.state.sideeffect.LoadSortCriteriaStateSideEffectHandler(accounts: Set<AccountId>, dispatch: suspend (MessageListEvent) -> Unit, logger: Logger, getSortCriteriaPerAccount: DomainContract.UseCase.GetSortCriteriaPerAccount)` replaces `LoadSortTypeStateSideEffectHandler`; the test file keeps its current name
- `net.thunderbird.feature.mail.message.list.internal.ui.state.sideeffect.ChangeSortCriteriaSideEffect(dispatch: suspend (MessageListEvent) -> Unit, logger: Logger, updateSortCriteria: DomainContract.UseCase.UpdateSortCriteria)`: a `StateSideEffectHandler<MessageListState, MessageListEvent>` with public `accept(event: MessageListEvent, newState: MessageListState): Boolean` and `suspend handle(oldState: MessageListState, newState: MessageListState)`

## Requirements

- `SortCriteria` throws `IllegalArgumentException` with these exact messages: `"Secondary sorting criterion must be null for $primary"` when `primary` is in `SecondaryNotRequiredForSortTypes` and `secondary` is not null; `"Secondary sorting criterion is missing for $primary"` when `primary` is any other sort type and `secondary` is null; `"Secondary sorting criterion $secondary is not supported for $primary"` when `primary` is any other sort type and `secondary` is not in `DateSortTypeOnly`
- `GetSortCriteriaPerAccount` returns the default criteria under the `null` key plus one entry per account returned by `LegacyAccountManager.getAccounts()`: the primary sort type comes from the account's `sortType` and its `sortAscending` flag (`false` when missing); the secondary comes from `sortAscending[SORT_DATE]` as `DateAsc` or `DateDesc`, and only when the primary requires a secondary, otherwise it is null
- `SortCriteriaLoaded` stores the map in the metadata while the state machine is warming up; the warming-up state is ready only once swipe actions, preferences and sort criteria are all loaded. `ChangeSortCriteria` replaces the entry for its account in any state
- `LoadSortCriteriaStateSideEffectHandler` accepts `LoadConfigurations`, calls `getSortCriteriaPerAccount` with its accounts and dispatches `SortCriteriaLoaded` with the result
- `ChangeSortCriteriaSideEffect.accept` is true only for `ChangeSortCriteria`. `handle` takes the current account from the folder in the old state (falling back to the new state), throws `IllegalArgumentException` with the message `The new sort criteria for account $accountId must not be null` when there are no criteria for that account, and calls `updateSortCriteria` only when the criteria changed

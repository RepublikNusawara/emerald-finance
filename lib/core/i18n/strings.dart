// App UI strings. English is the base; [SId] overrides every getter.
// Add a new string: add it to [S] (English) AND [SId] (Bahasa Indonesia).
// ignore_for_file: lines_longer_than_80_chars

class S {
  const S();

  String get code => 'en';

  // ---------------------------------------------------------------- Common
  String get cancel => 'Cancel';
  String get save => 'Save';
  String get saveChanges => 'Save changes';
  String get tryAgain => 'Try again';
  String get couldNotLoad => 'Could not load your data.';
  String get search => 'Search';
  String get select => 'Select';
  String get showPassword => 'Show password';
  String get hidePassword => 'Hide password';
  String get noDataYet => 'No data yet';
  String get notSet => 'Not set';
  String get notSelected => 'Not selected';
  String get or => 'or';
  String get delete => 'Delete';
  String stage(String n) => 'Stage $n';
  String comingIn(String stage) => 'Coming in $stage';

  // ---------------------------------------------------------------- Dates
  List<String> get monthsShort => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  List<String> get weekdays => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  String get goodMorning => 'Good morning';
  String get goodAfternoon => 'Good afternoon';
  String get goodEvening => 'Good evening';

  // ---------------------------------------------------------------- Navigation
  String get navHome => 'Home';
  String get navActivity => 'Activity';
  String get navGroups => 'Groups';
  String get navReports => 'Reports';
  String get addTransaction => 'Add transaction';

  // ---------------------------------------------------------------- Home
  String get notifications => 'Notifications';
  String get profile => 'Profile';
  String get manage => 'Manage';
  String get spendingOverview => 'Spending overview';
  String get reports => 'Reports';
  String get thisMonth => 'This month';
  String get recentActivity => 'Recent activity';
  String get seeAll => 'See all';
  String get noTransactionsYet => 'No transactions yet';
  String get noTransactionsMsg => 'Your latest income and expenses will appear here.';
  String get totalBalance => 'Total balance';
  String get connectAccountsMsg => 'Connect your accounts to see your balance.';
  String get income => 'Income';
  String get expenses => 'Expenses';
  String get accounts => 'Accounts';
  String get accountsSub => 'Wallets & banks';
  String get budgets => 'Budgets';
  String get budgetsSub => 'Spending limits';
  String get debts => 'Debts';
  String get debtsSub => 'Owe & owed';
  String get savings => 'Savings';
  String get savingsSub => 'Goals';

  // ---------------------------------------------------------------- Activity
  String get activity => 'Activity';
  String get searchTransactions => 'Search transactions';
  String get filterAll => 'All';
  String get filterTransfers => 'Transfers';
  String get filterGroups => 'Groups';
  String get historyTitle => 'Your history will live here';
  String historyMsg(String filter) => 'Income, expenses, transfers and group bills — grouped by day with search and filters ($filter selected).';

  // ---------------------------------------------------------------- Add transaction
  String get chooseWhatToRecord => 'Choose what you want to record.';
  String get incomeSub => 'Salary, transfers in, refunds';
  String get expense => 'Expense';
  String get expenseSub => 'Personal or shared spending';
  String get savingTransactions => 'Saving transactions';
  String get addIncome => 'Add income';
  String get addExpense => 'Add expense';
  String get saving => 'Saving';
  String get saveIncome => 'Save income';
  String get saveExpense => 'Save expense';
  String get amount => 'Amount';
  String currencyIs(String code) => 'Currency: $code';
  String get details => 'Details';
  String get category => 'Category';
  String get toAccount => 'To account';
  String get fromAccount => 'From account';
  String get date => 'Date';
  String get splitWithGroup => 'Split with a group';
  String get personalExpense => 'Personal expense';
  String get addNote => 'Add a note (optional)';

  // ---------------------------------------------------------------- Groups
  String get groups => 'Groups';
  String get splitBillsTitle => 'Split bills, settle up';
  String get splitBillsMsg => 'Trips, housemates, dinners — track who paid and who owes, then settle in a tap.';
  String get createGroup => 'Create group';
  String get joinGroup => 'Join group';
  String get yourGroups => 'Your groups';
  String get noGroups => 'No groups yet';
  String get noGroupsMsg => 'Groups you create or join will be listed here.';
  String get previewGroupLayout => 'Preview group layout';
  String get groupDetails => 'Group details';
  String get groupName => 'Group name';
  String groupId(String id) => 'ID: $id';
  String get totalSpent => 'Total spent';
  String get yourBalance => 'Your balance';
  String get tabExpenses => 'Expenses';
  String get tabBalances => 'Balances';
  String get tabMembers => 'Members';
  String get noSharedExpenses => 'No shared expenses';
  String get noSharedExpensesMsg => 'Bills added to this group appear here with who paid.';
  String get balancesMsg => 'Simplified debts between members will be calculated here.';
  String get membersMsg => 'Invite people by link or email.';
  String get settleUp => 'Settle up';

  // ---------------------------------------------------------------- Accounts / budgets / debts / savings / reports
  String get addAccount => 'Add account';
  String get netWorth => 'Net worth';
  String get liabilities => 'Liabilities';
  String get allAccounts => 'All accounts';
  String get noAccounts => 'No accounts yet';
  String get noAccountsMsg => 'Add cash, bank, e-wallet or credit card accounts to track balances.';
  String get createBudget => 'Create budget';
  String get noBudgetsSet => 'No budgets set';
  String get categories => 'Categories';
  String get planYourMonth => 'Plan your month';
  String get planYourMonthMsg => 'Set monthly limits per category and see how much is left at a glance.';
  String get recordDebt => 'Record a debt';
  String get youOwe => 'You owe';
  String get owedToYou => 'Owed to you';
  String get openDebts => 'Open debts';
  String get allClear => 'All clear';
  String get allClearMsg => 'Personal loans and IOUs — plus balances from your groups — will be tracked here.';
  String get savingsGoals => 'Savings goals';
  String get newGoal => 'New goal';
  String get goalName => 'Goal name';
  String get goalProgressEmpty => '— of —';
  String get startSavingsGoal => 'Start a savings goal';
  String get startSavingsGoalMsg => 'Holiday, emergency fund, new laptop — set a target and deadline, then watch progress grow.';
  String get week => 'Week';
  String get month => 'Month';
  String get year => 'Year';
  String get cashFlow => 'Cash flow';
  String get byCategory => 'By category';
  String get netWorthTrend => 'Net worth trend';
  String get caughtUp => "You're all caught up";
  String get caughtUpMsg => 'Budget alerts, group activity and payment reminders will show up here.';

  // ---------------------------------------------------------------- Profile
  String get settings => 'Settings';
  String get addYourName => 'Add your name';
  String get editProfile => 'Edit profile';
  String get country => 'Country';
  String get preferredCurrency => 'Preferred currency';
  String get language => 'Language';
  String get memberSince => 'Member since';
  String get signInMethod => 'Sign-in method';
  String get emailAndPassword => 'Email & password';
  String get money => 'Money';
  String get account => 'Account';
  String get accountSettings => 'Account settings';
  String get photoUpdated => 'Profile picture updated.';
  String get imageTooLarge => 'Image is larger than 2 MB. Choose a smaller one.';
  String get profileSaved => 'Profile saved.';
  String get photoHint => 'JPG, PNG or WebP · max 2 MB';
  String get changePhoto => 'Change photo';
  String get fullName => 'Full name';
  String get yourName => 'Your name';
  String get email => 'Email';
  String get emailHint => 'you@example.com';
  String get languageNote => 'The app switches language as soon as you save.';

  // ---------------------------------------------------------------- Password
  String get changePassword => 'Change password';
  String get passwordChanged => 'Password changed.';
  String linkSentTo(String email) => 'Link sent to $email to set a password.';
  String get socialNoPassword => 'You signed in with a social account, so there is no password yet. We can email you a link to create one.';
  String get emailMeLink => 'Email me a link';
  String get updatePassword => 'Update password';
  String get currentPassword => 'Current password';
  String get newPassword => 'New password';
  String get confirmNewPassword => 'Confirm new password';
  String get newPasswordMustDiffer => 'New password must be different';

  // ---------------------------------------------------------------- Settings
  String get editProfileSub => 'Name, photo, country, currency, language';
  String get appearance => 'Appearance';
  String get theme => 'Theme';
  String get themeSystem => 'System';
  String get themeLight => 'Light';
  String get themeDark => 'Dark';
  String get preferences => 'Preferences';
  String get defaultCurrency => 'Default currency';
  String get budgetAlerts => 'Budget alerts';
  String get budgetAlertsSub => 'When you get close to a limit';
  String get groupActivity => 'Group activity';
  String get groupActivitySub => 'New shared expenses and settlements';
  String get paymentReminders => 'Payment reminders';
  String get paymentRemindersSub => 'Debts and bills that are due';
  String get productUpdates => 'Product updates';
  String get productUpdatesSub => 'News and tips';
  String get prefsNote => 'Preferences are saved now; alerts start sending in a later stage.';
  String get session => 'Session';
  String get logOut => 'Log out';
  String get loggingOut => 'Logging out…';
  String get logOutQ => 'Log out?';
  String get logOutMsg => 'You will need to sign in again to access your data.';
  String get deleteAccount => 'Delete account';
  String get deleteAccountSub => 'Permanently remove your account and data';
  String get deleteAccountQ => 'Delete account?';
  String get deleteAccountMsg => 'This permanently deletes your profile, photo and all your data. This cannot be undone.';
  String get typeDeleteToConfirm => 'Type DELETE to confirm';
  String get about => 'About';
  String get backend => 'Backend';
  String get supabaseConnected => 'Supabase connected';
  String get supabaseNotConfigured => 'Supabase not configured (UI-only mode)';
  String get appVersion => 'v0.5.0';

  // ---------------------------------------------------------------- Auth
  String get welcomeBack => 'Welcome back';
  String get signInSub => 'Sign in to manage your money and shared expenses.';
  String get noAccountQ => "Don't have an account?";
  String get createOne => 'Create one';
  String get noBackendBuild => 'This build has no backend configured. Run with --dart-define-from-file=env.json.';
  String get password => 'Password';
  String get rememberMe => 'Remember me';
  String get forgotPasswordQ => 'Forgot password?';
  String get signIn => 'Sign in';
  String get resendConfirmation => 'Resend confirmation email';
  String get confirmationSent => 'Confirmation email sent.';
  String get confirmationSentAgain => 'Confirmation email sent again.';
  String get privacyNote => 'Your data is private and protected with row-level security.';
  String get almostThere => 'Almost there';
  String get confirmToActivate => 'Confirm your email to activate your account.';
  String get checkInbox => 'Check your inbox';
  String checkInboxMsg(String email) => 'We sent a confirmation link to $email. Open it on this device, then sign in.';
  String get backToSignIn => 'Back to sign in';
  String get sending => 'Sending…';
  String get resendEmail => 'Resend email';
  String get createAccount => 'Create account';
  String get createAccountSub => 'Track personal finances and split bills in one place.';
  String get alreadyHaveAccount => 'Already have an account?';
  String get selectYourCountry => 'Select your country';
  String get selectCurrency => 'Select currency';
  String get confirmPassword => 'Confirm password';
  String get resetPassword => 'Reset password';
  String get resetPasswordSub => "Enter your email and we'll send you a reset link.";
  String get emailSent => 'Email sent';
  String emailSentMsg(String email) => 'If an account exists for $email, you will receive a link to set a new password.';
  String get sendResetLink => 'Send reset link';
  String get setNewPassword => 'Set a new password';
  String get setNewPasswordSub => 'Choose a strong password you have not used before.';
  String get passwordUpdatedSignedIn => 'Password updated. You are signed in.';
  String continueWith(String name) => 'Continue with $name';
  String get setupNeeded => 'Setup needed';
  String signInNotSetUp(String name) => '$name sign-in is not set up yet.';


  // ---------------------------------------------------------------- Finance (Stage 03)
  String get currency => 'Currency';
  String get total => 'Total';
  String get transfer => 'Transfer';
  String get transferSub => 'Move money between your accounts';
  String get loading => 'Loading…';
  String get loadMore => 'Load more';
  String get today => 'Today';
  String get yesterday => 'Yesterday';
  List<String> get weekdaysShort => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String get uncategorized => 'Uncategorized';
  Map<String, String> get categoryNames => const {
        'salary': 'Salary', 'business': 'Business', 'freelance': 'Freelance',
        'investment': 'Investment', 'dividend': 'Dividend', 'bonus': 'Bonus',
        'rental_income': 'Rental Income', 'other_income': 'Other Income',
        'food': 'Food & Drinks', 'transport': 'Transportation', 'shopping': 'Shopping',
        'housing': 'Housing', 'utilities': 'Utilities', 'entertainment': 'Entertainment',
        'health': 'Health', 'education': 'Education', 'family': 'Family',
        'travel': 'Travel', 'others': 'Others',
      };
  // Accounts
  String get accCash => 'Cash';
  String get accBank => 'Bank';
  String get accEwallet => 'E-wallet';
  String get accCreditCard => 'Credit card';
  String get accSavings => 'Savings';
  String get accInvestment => 'Investment';
  String get accOther => 'Other';
  String get accountName => 'Account name';
  String get accountNameHint => 'e.g. BCA, Cash wallet';
  String get accountType => 'Account type';
  String get openingBalance => 'Opening balance';
  String get openingBalanceNote => 'The balance before you start tracking. Use a minus sign for credit card debt.';
  String get currencyLockedNote => 'Currency can only change while the account has no transactions.';
  String get editAccount => 'Edit account';
  String get addFirstAccount => 'Add your first account';
  String get accountSaved => 'Account saved.';
  String get accountDeleted => 'Account deleted.';
  String get deleteThisAccount => 'Delete this account';
  String deleteAccountQTitle(String name) => 'Delete "$name"?';
  String get deleteFinAccountMsg => 'All transactions in this account will also be deleted. This cannot be undone.';
  String get totalPerCurrency => 'Total per currency';
  // Transactions
  String get addTransfer => 'Transfer money';
  String get editIncome => 'Edit income';
  String get editExpense => 'Edit expense';
  String get editTransfer => 'Edit transfer';
  String get saveTransfer => 'Save transfer';
  String get amountSent => 'Amount sent';
  String amountReceived(String currency) => 'Amount received ($currency)';
  String get crossCurrencyNote => 'These accounts use different currencies. Enter the exchange rate (or the amount received) — it is required.';
  String get transferNotIncomeNote => 'Transfers between your own accounts are never counted as income or expenses.';
  String get transferNeedsTwo => 'You need at least two accounts to make a transfer.';
  String get selectAccount => 'Select an account';
  String get selectAccountForCurrency => 'Select an account to set the currency';
  String get selectCategory => 'Select a category';
  String get transactionSaved => 'Transaction saved.';
  String get transactionDeleted => 'Transaction deleted.';
  String get deleteTransaction => 'Delete transaction';
  String get deleteTransactionQ => 'Delete transaction?';
  String get deleteTransactionMsg => 'It will be removed from your balance and reports.';
  String get needAccountFirst => 'Add an account first';
  String get needAccountFirstMsg => 'Transactions are recorded in an account — cash, bank or e-wallet.';
  String get noTransactionsCta => 'Record your first income or expense to see it here.';
  String get noResults => 'No matches';
  String get noResultsMsg => 'Try a different word or filter.';
  String get groupActivityLater => 'Shared group expenses will appear here once groups are available.';
  // Dashboard
  String get rangeThisWeek => 'This week';
  String get rangeThisMonth => 'This month';
  String get rangeLastMonth => 'Last month';
  String get rangeThisYear => 'This year';
  String get rangeCustom => 'Custom';
  String get acrossAccounts => 'Across all your accounts';
  String alsoHold(String amounts) => 'Also: $amounts';
  String get remainingBudget => 'Remaining budget (month)';
  String get noBudgetYet => 'Budgets coming soon';
  String budgetOf(String limit) => 'of $limit this month';
  String get personalFinance => 'Personal finance';
  String get incomeVsExpense => 'Income vs expenses';
  String last6Months(String currency) => 'Last 6 months · $currency';
  String get spendingByCategory => 'Spending by category';
  String get noExpensesInRange => 'No expenses in this period';
  String moreCategories(int n) => '+ $n more categories';
  String get weeklySpending => 'Weekly spending';
  String get monthlyTrend => 'Monthly trend';
  String get netCashFlow => 'Net cash flow';
  String netCashFlow12(String currency) => 'Net cash flow, last 12 months · $currency';
  String get upcomingPayments => 'Upcoming payments';
  String get noUpcoming => 'Nothing due soon';
  String get noUpcomingMsg => 'Recurring expenses and debt deadlines for the next 30 days show here.';
  String get recurringBill => 'Recurring bill';
  String get owesYou => 'Owes you';
  String get youOweTo => 'You owe';
  String get overdue => 'Overdue';
  String dueOn(String date) => 'Due $date';
  String get sharedGroups => 'Shared groups';
  String get sharedGroupsSeparate => 'Group balances are kept separate from your personal totals.';
  String get welcomeSetupTitle => 'Let\'s set up your money';
  String get welcomeSetupMsg => 'Add an account (cash, bank or e-wallet) to start tracking your balance.';
  String get firstTransactionTitle => 'Record your first transaction';
  String get firstTransactionMsg => 'Add an income or expense — your dashboard updates instantly.';
  String get vAmountInvalid => 'Enter a valid amount';
  String get errCurrencyLocked => 'Currency cannot change once the account has transactions.';
  String get errReceivedRequired => 'Enter the amount received for a cross-currency transfer.';


  // ---------------------------------------------------------------- Stage 04
  String get comingSoon => 'Coming soon';
  String get edit => 'Edit';
  String get open => 'Open';
  String get clear => 'Clear';
  String get reset => 'Reset';
  String get apply => 'Apply';
  String get remove => 'Remove';
  String get replace => 'Replace';
  String get incomeCategory => 'Income category';
  String get expenseCategory => 'Expense category';
  String get receivingAccount => 'Receiving account';
  String get paymentAccount => 'Payment account';
  String get merchant => 'Merchant';
  String get merchantHint => 'e.g. Indomaret, Uber, Netflix';
  String get description => 'Description';
  String get descriptionHint => 'What was it for?';
  String get notes => 'Notes';
  String get notesHint => 'Notes (optional)';
  String vTooLong(int max) => 'Maximum $max characters';
  String get attachment => 'Attachment';
  String get receiptAttachment => 'Receipt';
  String get addAttachment => 'Add photo or PDF';
  String get attachmentHint => 'JPG, PNG, WebP, HEIC or PDF · max 10 MB · private to you';
  String get attachmentSaved => 'Saved attachment';
  String get attachmentTooLarge => 'File is larger than 10 MB.';
  String get attachmentTypeError => 'Only images or PDF files are allowed.';
  String get takePhoto => 'Take a photo';
  String get chooseImage => 'Choose an image';
  String get chooseFile => 'Choose a file (PDF or image)';
  String get transactionDetails => 'Transaction details';
  String get fromRecurring => 'Created by a recurring schedule';
  // Filters
  String get searchTransactionsHint => 'Search description, merchant, notes';
  String get filtersAndSort => 'Filters & sort';
  String get allCategories => 'All categories';
  String get anyDate => 'Any date';
  String get sortBy => 'Sort by';
  String get newestFirst => 'Newest first';
  String get oldestFirst => 'Oldest first';
  // Recurring
  String get recurringTransactions => 'Recurring transactions';
  String get repeat => 'Repeat';
  String get doesNotRepeat => 'Does not repeat';
  String get frequency => 'Frequency';
  String frequencyName(String f) => switch (f) {
        'daily' => 'Daily',
        'weekly' => 'Weekly',
        'biweekly' => 'Every 2 weeks',
        'yearly' => 'Yearly',
        _ => 'Monthly',
      };
  String get firstDate => 'First date';
  String get nextDate => 'Next date';
  String get endDate => 'End date';
  String get noEndDate => 'No end date';
  String nextOn(String date) => 'Next $date';
  String lastPosted(String date) => 'Last posted $date';
  String get recurringAutoNote => 'Each occurrence is recorded automatically on its date, even when the app is closed.';
  String get saveRecurring => 'Save schedule';
  String get recurringSaved => 'Schedule saved.';
  String get recurringPaused => 'Schedule paused.';
  String get recurringResumed => 'Schedule resumed.';
  String get recurringCancelled => 'Schedule cancelled.';
  String get recurringDeleted => 'Schedule deleted.';
  String get editRecurring => 'Recurring schedule';
  String get newRecurring => 'New recurring transaction';
  String get recurringIncome => 'Recurring income';
  String get recurringExpense => 'Recurring expense';
  String get recurringPageNote => 'Salary, rent, subscriptions… Due items are posted to your account automatically. Changing the frequency or next date restarts the schedule from that date.';
  String get noRecurring => 'No recurring transactions';
  String get noRecurringMsg => 'Create one, or switch on "Repeat" when adding an income or expense.';
  String get statusActive => 'Active';
  String get statusPaused => 'Paused';
  String get statusCancelled => 'Cancelled';
  String get statusEnded => 'Ended';
  String get statusFinished => 'Cancelled & ended';
  String get pauseSchedule => 'Pause';
  String get resumeSchedule => 'Resume';
  String get cancelSchedule => 'Cancel schedule';
  String get cancelScheduleQ => 'Cancel this schedule?';
  String get cancelScheduleMsg => 'No new transactions will be created. Past transactions are kept.';
  String get deleteSchedule => 'Delete schedule';
  String get deleteScheduleQ => 'Delete this schedule?';
  String get deleteScheduleMsg => 'The schedule is removed. Transactions it already created are kept.';


  // ---------------------------------------------------------------- Stage 05
  String get combinedByCurrency => 'Combined balance by currency';
  String accountsCount(int n) => n == 1 ? '1 account' : '$n accounts';
  String get currentBalance => 'Current balance';
  String openingBalanceIs(String v) => 'Opening balance $v';
  String get accountTransactions => 'Transactions in this account';
  String get noAccountTransactions => 'Income, expenses and transfers for this account will appear here.';
  String get accountNotFound => 'Account not found.';
  String get archive => 'Archive';
  String get archived => 'Archived';
  String get archivedAccounts => 'Archived accounts';
  String get archiveAccount => 'Archive account';
  String get unarchiveAccount => 'Restore account';
  String archiveAccountQ(String name) => 'Archive "$name"?';
  String get archiveAccountMsg => 'It is hidden from pickers and totals and can\'t receive new transactions. History is kept and you can restore it anytime.';
  String get accountArchived => 'Account archived.';
  String get accountUnarchived => 'Account restored.';
  String get archivedAccountNote => 'This account is archived. It is excluded from totals and can\'t receive new transactions.';
  String get noActiveAccounts => 'All accounts are archived';
  String get noActiveAccountsMsg => 'Restore an archived account or add a new one.';
  String exchangeRateLabel(String from, String to) => 'Exchange rate (1 $from = ? $to)';
  String get vRateRequired => 'Enter the exchange rate';
  String get duplicateTransferQ => 'Possible duplicate';
  String get duplicateTransferMsg => 'An identical transfer (same accounts, amount and date) was saved a few minutes ago. Save another one?';
  String get saveAnyway => 'Save anyway';
  String get errAccountArchived => 'This account is archived. Restore it to add transactions.';

  // ---------------------------------------------------------------- Errors
  String get errNetwork => 'Network problem. Check your connection and try again.';
  String get errInvalidCredentials => 'Incorrect email or password.';
  String get errEmailNotConfirmed => 'Please confirm your email first. Check your inbox.';
  String get errUserExists => 'An account with this email already exists.';
  String get errWeakPassword => 'Password is too weak. Use at least 8 characters with letters and numbers.';
  String get errSamePassword => 'New password must be different from the current one.';
  String get errRateLimit => 'Too many attempts. Please wait a few minutes.';
  String get errInvalidEmail => 'Please enter a valid email address.';
  String get errSessionExpired => 'Your session has expired. Please sign in again.';
  String get errProviderDisabled => 'This sign-in method is not enabled yet.';
  String get errSaveFailed => 'Could not save your changes. Please try again.';
  String errUploadFailed(String msg) => 'Upload failed: $msg';
  String get errGeneric => 'Something went wrong. Please try again.';
  String get errNotSignedIn => 'You are not signed in.';
  String get errWrongCurrentPassword => 'Current password is incorrect.';
  String get errNoBackend => 'Supabase is not configured for this build.';

  // ---------------------------------------------------------------- Validation
  String isRequired(String field) => '$field is required';
  String get vEmailRequired => 'Email is required';
  String get vEmailInvalid => 'Enter a valid email address';
  String get vPasswordRequired => 'Password is required';
  String get vPasswordMin => 'Use at least 8 characters';
  String get vPasswordMix => 'Include at least one letter and one number';
  String get vPasswordsMismatch => 'Passwords do not match';
  String get vFullName => 'Enter your full name';
  String get vNameTooLong => 'Name is too long';
  String get vSelectCountry => 'Select your country';
  String get vSelectCurrency => 'Select a currency';
}

class SId extends S {
  const SId();

  @override String get code => 'id';

  // Common
  @override String get cancel => 'Batal';
  @override String get save => 'Simpan';
  @override String get saveChanges => 'Simpan perubahan';
  @override String get tryAgain => 'Coba lagi';
  @override String get couldNotLoad => 'Gagal memuat data kamu.';
  @override String get search => 'Cari';
  @override String get select => 'Pilih';
  @override String get showPassword => 'Tampilkan kata sandi';
  @override String get hidePassword => 'Sembunyikan kata sandi';
  @override String get noDataYet => 'Belum ada data';
  @override String get notSet => 'Belum diatur';
  @override String get notSelected => 'Belum dipilih';
  @override String get or => 'atau';
  @override String get delete => 'Hapus';
  @override String stage(String n) => 'Tahap $n';
  @override String comingIn(String stage) => 'Hadir di $stage';

  // Dates
  @override List<String> get monthsShort => const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  @override List<String> get weekdays => const ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  @override String get goodMorning => 'Selamat pagi';
  @override String get goodAfternoon => 'Selamat siang';
  @override String get goodEvening => 'Selamat malam';

  // Navigation
  @override String get navHome => 'Beranda';
  @override String get navActivity => 'Aktivitas';
  @override String get navGroups => 'Grup';
  @override String get navReports => 'Laporan';
  @override String get addTransaction => 'Tambah transaksi';

  // Home
  @override String get notifications => 'Notifikasi';
  @override String get profile => 'Profil';
  @override String get manage => 'Kelola';
  @override String get spendingOverview => 'Ringkasan pengeluaran';
  @override String get reports => 'Laporan';
  @override String get thisMonth => 'Bulan ini';
  @override String get recentActivity => 'Aktivitas terbaru';
  @override String get seeAll => 'Lihat semua';
  @override String get noTransactionsYet => 'Belum ada transaksi';
  @override String get noTransactionsMsg => 'Pemasukan dan pengeluaran terbarumu akan muncul di sini.';
  @override String get totalBalance => 'Total saldo';
  @override String get connectAccountsMsg => 'Hubungkan akunmu untuk melihat saldo.';
  @override String get income => 'Pemasukan';
  @override String get expenses => 'Pengeluaran';
  @override String get accounts => 'Akun';
  @override String get accountsSub => 'Dompet & bank';
  @override String get budgets => 'Anggaran';
  @override String get budgetsSub => 'Batas belanja';
  @override String get debts => 'Utang';
  @override String get debtsSub => 'Utang & piutang';
  @override String get savings => 'Tabungan';
  @override String get savingsSub => 'Target';

  // Activity
  @override String get activity => 'Aktivitas';
  @override String get searchTransactions => 'Cari transaksi';
  @override String get filterAll => 'Semua';
  @override String get filterTransfers => 'Transfer';
  @override String get filterGroups => 'Grup';
  @override String get historyTitle => 'Riwayatmu akan tampil di sini';
  @override String historyMsg(String filter) => 'Pemasukan, pengeluaran, transfer, dan tagihan grup — dikelompokkan per hari dengan pencarian dan filter (filter: $filter).';

  // Add transaction
  @override String get chooseWhatToRecord => 'Pilih yang ingin kamu catat.';
  @override String get incomeSub => 'Gaji, transfer masuk, pengembalian dana';
  @override String get expense => 'Pengeluaran';
  @override String get expenseSub => 'Belanja pribadi atau bersama';
  @override String get savingTransactions => 'Menyimpan transaksi';
  @override String get addIncome => 'Tambah pemasukan';
  @override String get addExpense => 'Tambah pengeluaran';
  @override String get saving => 'Menyimpan';
  @override String get saveIncome => 'Simpan pemasukan';
  @override String get saveExpense => 'Simpan pengeluaran';
  @override String get amount => 'Jumlah';
  @override String currencyIs(String code) => 'Mata uang: $code';
  @override String get details => 'Detail';
  @override String get category => 'Kategori';
  @override String get toAccount => 'Ke akun';
  @override String get fromAccount => 'Dari akun';
  @override String get date => 'Tanggal';
  @override String get splitWithGroup => 'Bagi dengan grup';
  @override String get personalExpense => 'Pengeluaran pribadi';
  @override String get addNote => 'Tambah catatan (opsional)';

  // Groups
  @override String get groups => 'Grup';
  @override String get splitBillsTitle => 'Bagi tagihan, lunasi';
  @override String get splitBillsMsg => 'Liburan, teman kos, makan bareng — catat siapa yang bayar dan siapa yang berutang, lalu lunasi sekali ketuk.';
  @override String get createGroup => 'Buat grup';
  @override String get joinGroup => 'Gabung grup';
  @override String get yourGroups => 'Grup kamu';
  @override String get noGroups => 'Belum ada grup';
  @override String get noGroupsMsg => 'Grup yang kamu buat atau ikuti akan tampil di sini.';
  @override String get previewGroupLayout => 'Pratinjau tampilan grup';
  @override String get groupDetails => 'Detail grup';
  @override String get groupName => 'Nama grup';
  @override String groupId(String id) => 'ID: $id';
  @override String get totalSpent => 'Total belanja';
  @override String get yourBalance => 'Saldo kamu';
  @override String get tabExpenses => 'Pengeluaran';
  @override String get tabBalances => 'Saldo';
  @override String get tabMembers => 'Anggota';
  @override String get noSharedExpenses => 'Belum ada pengeluaran bersama';
  @override String get noSharedExpensesMsg => 'Tagihan grup akan tampil di sini beserta siapa yang membayar.';
  @override String get balancesMsg => 'Utang antar anggota akan dihitung dan disederhanakan di sini.';
  @override String get membersMsg => 'Undang orang lewat link atau email.';
  @override String get settleUp => 'Lunasi';

  // Accounts / budgets / debts / savings / reports
  @override String get addAccount => 'Tambah akun';
  @override String get netWorth => 'Kekayaan bersih';
  @override String get liabilities => 'Kewajiban';
  @override String get allAccounts => 'Semua akun';
  @override String get noAccounts => 'Belum ada akun';
  @override String get noAccountsMsg => 'Tambahkan akun tunai, bank, e-wallet, atau kartu kredit untuk memantau saldo.';
  @override String get createBudget => 'Buat anggaran';
  @override String get noBudgetsSet => 'Belum ada anggaran';
  @override String get categories => 'Kategori';
  @override String get planYourMonth => 'Rencanakan bulanmu';
  @override String get planYourMonthMsg => 'Atur batas bulanan per kategori dan lihat sisanya sekilas.';
  @override String get recordDebt => 'Catat utang';
  @override String get youOwe => 'Utang kamu';
  @override String get owedToYou => 'Piutang kamu';
  @override String get openDebts => 'Utang aktif';
  @override String get allClear => 'Semua lunas';
  @override String get allClearMsg => 'Pinjaman pribadi dan utang — termasuk saldo dari grup — akan dicatat di sini.';
  @override String get savingsGoals => 'Target tabungan';
  @override String get newGoal => 'Target baru';
  @override String get goalName => 'Nama target';
  @override String get goalProgressEmpty => '— dari —';
  @override String get startSavingsGoal => 'Mulai target tabungan';
  @override String get startSavingsGoalMsg => 'Liburan, dana darurat, laptop baru — tentukan target dan tenggat, lalu pantau perkembangannya.';
  @override String get week => 'Minggu';
  @override String get month => 'Bulan';
  @override String get year => 'Tahun';
  @override String get cashFlow => 'Arus kas';
  @override String get byCategory => 'Per kategori';
  @override String get netWorthTrend => 'Tren kekayaan bersih';
  @override String get caughtUp => 'Tidak ada notifikasi baru';
  @override String get caughtUpMsg => 'Peringatan anggaran, aktivitas grup, dan pengingat pembayaran akan muncul di sini.';

  // Profile
  @override String get settings => 'Pengaturan';
  @override String get addYourName => 'Tambahkan namamu';
  @override String get editProfile => 'Edit profil';
  @override String get country => 'Negara';
  @override String get preferredCurrency => 'Mata uang utama';
  @override String get language => 'Bahasa';
  @override String get memberSince => 'Bergabung sejak';
  @override String get signInMethod => 'Metode masuk';
  @override String get emailAndPassword => 'Email & kata sandi';
  @override String get money => 'Keuangan';
  @override String get account => 'Akun';
  @override String get accountSettings => 'Pengaturan akun';
  @override String get photoUpdated => 'Foto profil diperbarui.';
  @override String get imageTooLarge => 'Gambar lebih dari 2 MB. Pilih yang lebih kecil.';
  @override String get profileSaved => 'Profil tersimpan.';
  @override String get photoHint => 'JPG, PNG, atau WebP · maks 2 MB';
  @override String get changePhoto => 'Ganti foto';
  @override String get fullName => 'Nama lengkap';
  @override String get yourName => 'Nama kamu';
  @override String get email => 'Email';
  @override String get emailHint => 'kamu@contoh.com';
  @override String get languageNote => 'Bahasa aplikasi langsung berganti setelah kamu menyimpan.';

  // Password
  @override String get changePassword => 'Ganti kata sandi';
  @override String get passwordChanged => 'Kata sandi diganti.';
  @override String linkSentTo(String email) => 'Link untuk membuat kata sandi dikirim ke $email.';
  @override String get socialNoPassword => 'Kamu masuk dengan akun sosial, jadi belum punya kata sandi. Kami bisa mengirim link ke emailmu untuk membuatnya.';
  @override String get emailMeLink => 'Kirim link ke email';
  @override String get updatePassword => 'Perbarui kata sandi';
  @override String get currentPassword => 'Kata sandi saat ini';
  @override String get newPassword => 'Kata sandi baru';
  @override String get confirmNewPassword => 'Konfirmasi kata sandi baru';
  @override String get newPasswordMustDiffer => 'Kata sandi baru harus berbeda';

  // Settings
  @override String get editProfileSub => 'Nama, foto, negara, mata uang, bahasa';
  @override String get appearance => 'Tampilan';
  @override String get theme => 'Tema';
  @override String get themeSystem => 'Sistem';
  @override String get themeLight => 'Terang';
  @override String get themeDark => 'Gelap';
  @override String get preferences => 'Preferensi';
  @override String get defaultCurrency => 'Mata uang utama';
  @override String get budgetAlerts => 'Peringatan anggaran';
  @override String get budgetAlertsSub => 'Saat mendekati batas';
  @override String get groupActivity => 'Aktivitas grup';
  @override String get groupActivitySub => 'Pengeluaran bersama dan pelunasan baru';
  @override String get paymentReminders => 'Pengingat pembayaran';
  @override String get paymentRemindersSub => 'Utang dan tagihan yang jatuh tempo';
  @override String get productUpdates => 'Info produk';
  @override String get productUpdatesSub => 'Berita dan tips';
  @override String get prefsNote => 'Preferensi sudah tersimpan; notifikasi mulai dikirim di tahap berikutnya.';
  @override String get session => 'Sesi';
  @override String get logOut => 'Keluar';
  @override String get loggingOut => 'Sedang keluar…';
  @override String get logOutQ => 'Keluar?';
  @override String get logOutMsg => 'Kamu perlu masuk lagi untuk mengakses datamu.';
  @override String get deleteAccount => 'Hapus akun';
  @override String get deleteAccountSub => 'Hapus akun dan datamu secara permanen';
  @override String get deleteAccountQ => 'Hapus akun?';
  @override String get deleteAccountMsg => 'Profil, foto, dan semua datamu akan dihapus permanen. Tindakan ini tidak bisa dibatalkan.';
  @override String get typeDeleteToConfirm => 'Ketik DELETE untuk konfirmasi';
  @override String get about => 'Tentang';
  @override String get backend => 'Server';
  @override String get supabaseConnected => 'Supabase terhubung';
  @override String get supabaseNotConfigured => 'Supabase belum diatur (mode tampilan saja)';
  @override String get appVersion => 'v0.5.0';

  // Auth
  @override String get welcomeBack => 'Selamat datang kembali';
  @override String get signInSub => 'Masuk untuk mengelola keuangan dan pengeluaran bersama.';
  @override String get noAccountQ => 'Belum punya akun?';
  @override String get createOne => 'Daftar';
  @override String get noBackendBuild => 'Build ini belum terhubung ke server. Jalankan dengan --dart-define-from-file=env.json.';
  @override String get password => 'Kata sandi';
  @override String get rememberMe => 'Ingat saya';
  @override String get forgotPasswordQ => 'Lupa kata sandi?';
  @override String get signIn => 'Masuk';
  @override String get resendConfirmation => 'Kirim ulang email konfirmasi';
  @override String get confirmationSent => 'Email konfirmasi terkirim.';
  @override String get confirmationSentAgain => 'Email konfirmasi dikirim ulang.';
  @override String get privacyNote => 'Datamu bersifat pribadi dan dilindungi keamanan tingkat baris (RLS).';
  @override String get almostThere => 'Sedikit lagi';
  @override String get confirmToActivate => 'Konfirmasi emailmu untuk mengaktifkan akun.';
  @override String get checkInbox => 'Cek kotak masuk';
  @override String checkInboxMsg(String email) => 'Kami mengirim link konfirmasi ke $email. Buka di perangkat ini, lalu masuk.';
  @override String get backToSignIn => 'Kembali ke halaman masuk';
  @override String get sending => 'Mengirim…';
  @override String get resendEmail => 'Kirim ulang email';
  @override String get createAccount => 'Buat akun';
  @override String get createAccountSub => 'Catat keuangan pribadi dan bagi tagihan di satu tempat.';
  @override String get alreadyHaveAccount => 'Sudah punya akun?';
  @override String get selectYourCountry => 'Pilih negaramu';
  @override String get selectCurrency => 'Pilih mata uang';
  @override String get confirmPassword => 'Konfirmasi kata sandi';
  @override String get resetPassword => 'Atur ulang kata sandi';
  @override String get resetPasswordSub => 'Masukkan emailmu, kami akan mengirim link untuk mengatur ulang.';
  @override String get emailSent => 'Email terkirim';
  @override String emailSentMsg(String email) => 'Jika ada akun dengan email $email, kamu akan menerima link untuk membuat kata sandi baru.';
  @override String get sendResetLink => 'Kirim link reset';
  @override String get setNewPassword => 'Buat kata sandi baru';
  @override String get setNewPasswordSub => 'Pilih kata sandi kuat yang belum pernah kamu pakai.';
  @override String get passwordUpdatedSignedIn => 'Kata sandi diperbarui. Kamu sudah masuk.';
  @override String continueWith(String name) => 'Lanjut dengan $name';
  @override String get setupNeeded => 'Perlu diatur';
  @override String signInNotSetUp(String name) => 'Masuk dengan $name belum diatur.';


  // Finance (Stage 03)
  @override String get currency => 'Mata uang';
  @override String get total => 'Total';
  @override String get transfer => 'Transfer';
  @override String get transferSub => 'Pindahkan uang antar akunmu';
  @override String get loading => 'Memuat…';
  @override String get loadMore => 'Muat lagi';
  @override String get today => 'Hari ini';
  @override String get yesterday => 'Kemarin';
  @override List<String> get weekdaysShort => const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  @override String get uncategorized => 'Tanpa kategori';
  @override Map<String, String> get categoryNames => const {
        'salary': 'Gaji', 'business': 'Usaha', 'freelance': 'Freelance',
        'investment': 'Investasi', 'dividend': 'Dividen', 'bonus': 'Bonus',
        'rental_income': 'Pendapatan sewa', 'other_income': 'Pemasukan lain',
        'food': 'Makan & minum', 'transport': 'Transportasi', 'shopping': 'Belanja',
        'housing': 'Tempat tinggal', 'utilities': 'Utilitas (listrik, air, internet)', 'entertainment': 'Hiburan',
        'health': 'Kesehatan', 'education': 'Pendidikan', 'family': 'Keluarga',
        'travel': 'Perjalanan', 'others': 'Lainnya',
      };
  // Accounts
  @override String get accCash => 'Tunai';
  @override String get accBank => 'Bank';
  @override String get accEwallet => 'E-wallet';
  @override String get accCreditCard => 'Kartu kredit';
  @override String get accSavings => 'Tabungan';
  @override String get accInvestment => 'Investasi';
  @override String get accOther => 'Lainnya';
  @override String get accountName => 'Nama akun';
  @override String get accountNameHint => 'mis. BCA, Dompet tunai';
  @override String get accountType => 'Jenis akun';
  @override String get openingBalance => 'Saldo awal';
  @override String get openingBalanceNote => 'Saldo sebelum mulai dicatat. Pakai tanda minus untuk utang kartu kredit.';
  @override String get currencyLockedNote => 'Mata uang hanya bisa diganti selama akun belum punya transaksi.';
  @override String get editAccount => 'Edit akun';
  @override String get addFirstAccount => 'Tambah akun pertamamu';
  @override String get accountSaved => 'Akun tersimpan.';
  @override String get accountDeleted => 'Akun dihapus.';
  @override String get deleteThisAccount => 'Hapus akun ini';
  @override String deleteAccountQTitle(String name) => 'Hapus "$name"?';
  @override String get deleteFinAccountMsg => 'Semua transaksi di akun ini juga akan terhapus. Tindakan ini tidak bisa dibatalkan.';
  @override String get totalPerCurrency => 'Total per mata uang';
  // Transactions
  @override String get addTransfer => 'Transfer uang';
  @override String get editIncome => 'Edit pemasukan';
  @override String get editExpense => 'Edit pengeluaran';
  @override String get editTransfer => 'Edit transfer';
  @override String get saveTransfer => 'Simpan transfer';
  @override String get amountSent => 'Jumlah dikirim';
  @override String amountReceived(String currency) => 'Jumlah diterima ($currency)';
  @override String get crossCurrencyNote => 'Mata uang kedua akun berbeda. Isi kurs (atau jumlah yang diterima) — wajib diisi.';
  @override String get transferNotIncomeNote => 'Transfer antar akunmu sendiri tidak pernah dihitung sebagai pemasukan atau pengeluaran.';
  @override String get transferNeedsTwo => 'Kamu perlu minimal dua akun untuk transfer.';
  @override String get selectAccount => 'Pilih akun';
  @override String get selectAccountForCurrency => 'Pilih akun untuk menentukan mata uang';
  @override String get selectCategory => 'Pilih kategori';
  @override String get transactionSaved => 'Transaksi tersimpan.';
  @override String get transactionDeleted => 'Transaksi dihapus.';
  @override String get deleteTransaction => 'Hapus transaksi';
  @override String get deleteTransactionQ => 'Hapus transaksi?';
  @override String get deleteTransactionMsg => 'Transaksi akan dihapus dari saldo dan laporanmu.';
  @override String get needAccountFirst => 'Tambah akun dulu';
  @override String get needAccountFirstMsg => 'Transaksi dicatat di sebuah akun — tunai, bank, atau e-wallet.';
  @override String get noTransactionsCta => 'Catat pemasukan atau pengeluaran pertamamu agar tampil di sini.';
  @override String get noResults => 'Tidak ditemukan';
  @override String get noResultsMsg => 'Coba kata atau filter lain.';
  @override String get groupActivityLater => 'Pengeluaran grup akan tampil di sini setelah fitur grup tersedia.';
  // Dashboard
  @override String get rangeThisWeek => 'Minggu ini';
  @override String get rangeThisMonth => 'Bulan ini';
  @override String get rangeLastMonth => 'Bulan lalu';
  @override String get rangeThisYear => 'Tahun ini';
  @override String get rangeCustom => 'Pilih tanggal';
  @override String get acrossAccounts => 'Dari semua akunmu';
  @override String alsoHold(String amounts) => 'Juga: $amounts';
  @override String get remainingBudget => 'Sisa anggaran (bulan ini)';
  @override String get noBudgetYet => 'Anggaran segera hadir';
  @override String budgetOf(String limit) => 'dari $limit bulan ini';
  @override String get personalFinance => 'Keuangan pribadi';
  @override String get incomeVsExpense => 'Pemasukan vs pengeluaran';
  @override String last6Months(String currency) => '6 bulan terakhir · $currency';
  @override String get spendingByCategory => 'Pengeluaran per kategori';
  @override String get noExpensesInRange => 'Belum ada pengeluaran di periode ini';
  @override String moreCategories(int n) => '+ $n kategori lainnya';
  @override String get weeklySpending => 'Pengeluaran mingguan';
  @override String get monthlyTrend => 'Tren bulanan';
  @override String get netCashFlow => 'Arus kas bersih';
  @override String netCashFlow12(String currency) => 'Arus kas bersih, 12 bulan terakhir · $currency';
  @override String get upcomingPayments => 'Pembayaran mendatang';
  @override String get noUpcoming => 'Belum ada yang jatuh tempo';
  @override String get noUpcomingMsg => 'Pengeluaran rutin dan tenggat utang 30 hari ke depan tampil di sini.';
  @override String get recurringBill => 'Tagihan rutin';
  @override String get owesYou => 'Berutang padamu';
  @override String get youOweTo => 'Utangmu';
  @override String get overdue => 'Lewat jatuh tempo';
  @override String dueOn(String date) => 'Jatuh tempo $date';
  @override String get sharedGroups => 'Grup bersama';
  @override String get sharedGroupsSeparate => 'Saldo grup dipisahkan dari total keuangan pribadimu.';
  @override String get welcomeSetupTitle => 'Yuk, atur keuanganmu';
  @override String get welcomeSetupMsg => 'Tambahkan akun (tunai, bank, atau e-wallet) untuk mulai mencatat saldo.';
  @override String get firstTransactionTitle => 'Catat transaksi pertamamu';
  @override String get firstTransactionMsg => 'Tambahkan pemasukan atau pengeluaran — dashboard langsung terbarui.';
  @override String get vAmountInvalid => 'Masukkan jumlah yang valid';
  @override String get errCurrencyLocked => 'Mata uang tidak bisa diganti karena akun sudah punya transaksi.';
  @override String get errReceivedRequired => 'Isi jumlah yang diterima untuk transfer beda mata uang.';


  // Stage 04
  @override String get comingSoon => 'Segera hadir';
  @override String get edit => 'Edit';
  @override String get open => 'Buka';
  @override String get clear => 'Hapus';
  @override String get reset => 'Atur ulang';
  @override String get apply => 'Terapkan';
  @override String get remove => 'Hapus';
  @override String get replace => 'Ganti';
  @override String get incomeCategory => 'Kategori pemasukan';
  @override String get expenseCategory => 'Kategori pengeluaran';
  @override String get receivingAccount => 'Akun penerima';
  @override String get paymentAccount => 'Akun pembayaran';
  @override String get merchant => 'Merchant / toko';
  @override String get merchantHint => 'mis. Indomaret, Gojek, Netflix';
  @override String get description => 'Deskripsi';
  @override String get descriptionHint => 'Untuk apa?';
  @override String get notes => 'Catatan';
  @override String get notesHint => 'Catatan (opsional)';
  @override String vTooLong(int max) => 'Maksimal $max karakter';
  @override String get attachment => 'Lampiran';
  @override String get receiptAttachment => 'Struk / bukti';
  @override String get addAttachment => 'Tambah foto atau PDF';
  @override String get attachmentHint => 'JPG, PNG, WebP, HEIC, atau PDF · maks 10 MB · hanya bisa dilihat olehmu';
  @override String get attachmentSaved => 'Lampiran tersimpan';
  @override String get attachmentTooLarge => 'Ukuran file lebih dari 10 MB.';
  @override String get attachmentTypeError => 'Hanya gambar atau file PDF yang diperbolehkan.';
  @override String get takePhoto => 'Ambil foto';
  @override String get chooseImage => 'Pilih gambar';
  @override String get chooseFile => 'Pilih file (PDF atau gambar)';
  @override String get transactionDetails => 'Detail transaksi';
  @override String get fromRecurring => 'Dibuat oleh jadwal rutin';
  // Filters
  @override String get searchTransactionsHint => 'Cari deskripsi, merchant, catatan';
  @override String get filtersAndSort => 'Filter & urutan';
  @override String get allCategories => 'Semua kategori';
  @override String get anyDate => 'Semua tanggal';
  @override String get sortBy => 'Urutkan';
  @override String get newestFirst => 'Terbaru dulu';
  @override String get oldestFirst => 'Terlama dulu';
  // Recurring
  @override String get recurringTransactions => 'Transaksi rutin';
  @override String get repeat => 'Ulangi';
  @override String get doesNotRepeat => 'Tidak berulang';
  @override String get frequency => 'Frekuensi';
  @override String frequencyName(String f) => switch (f) {
        'daily' => 'Harian',
        'weekly' => 'Mingguan',
        'biweekly' => 'Tiap 2 minggu',
        'yearly' => 'Tahunan',
        _ => 'Bulanan',
      };
  @override String get firstDate => 'Tanggal pertama';
  @override String get nextDate => 'Tanggal berikutnya';
  @override String get endDate => 'Tanggal berakhir';
  @override String get noEndDate => 'Tanpa tanggal berakhir';
  @override String nextOn(String date) => 'Berikutnya $date';
  @override String lastPosted(String date) => 'Terakhir dicatat $date';
  @override String get recurringAutoNote => 'Setiap jadwal dicatat otomatis pada tanggalnya, walaupun aplikasi tidak dibuka.';
  @override String get saveRecurring => 'Simpan jadwal';
  @override String get recurringSaved => 'Jadwal tersimpan.';
  @override String get recurringPaused => 'Jadwal dijeda.';
  @override String get recurringResumed => 'Jadwal dilanjutkan.';
  @override String get recurringCancelled => 'Jadwal dibatalkan.';
  @override String get recurringDeleted => 'Jadwal dihapus.';
  @override String get editRecurring => 'Jadwal rutin';
  @override String get newRecurring => 'Transaksi rutin baru';
  @override String get recurringIncome => 'Pemasukan rutin';
  @override String get recurringExpense => 'Pengeluaran rutin';
  @override String get recurringPageNote => 'Gaji, sewa, langganan… Transaksi yang jatuh tempo dicatat otomatis ke akunmu. Mengganti frekuensi atau tanggal berikutnya akan memulai ulang jadwal dari tanggal itu.';
  @override String get noRecurring => 'Belum ada transaksi rutin';
  @override String get noRecurringMsg => 'Buat baru, atau nyalakan "Ulangi" saat menambah pemasukan atau pengeluaran.';
  @override String get statusActive => 'Aktif';
  @override String get statusPaused => 'Dijeda';
  @override String get statusCancelled => 'Dibatalkan';
  @override String get statusEnded => 'Selesai';
  @override String get statusFinished => 'Dibatalkan & selesai';
  @override String get pauseSchedule => 'Jeda';
  @override String get resumeSchedule => 'Lanjutkan';
  @override String get cancelSchedule => 'Batalkan jadwal';
  @override String get cancelScheduleQ => 'Batalkan jadwal ini?';
  @override String get cancelScheduleMsg => 'Tidak akan ada transaksi baru. Transaksi lama tetap disimpan.';
  @override String get deleteSchedule => 'Hapus jadwal';
  @override String get deleteScheduleQ => 'Hapus jadwal ini?';
  @override String get deleteScheduleMsg => 'Jadwal dihapus. Transaksi yang sudah dibuat tetap disimpan.';


  // Stage 05
  @override String get combinedByCurrency => 'Total saldo per mata uang';
  @override String accountsCount(int n) => '$n akun';
  @override String get currentBalance => 'Saldo saat ini';
  @override String openingBalanceIs(String v) => 'Saldo awal $v';
  @override String get accountTransactions => 'Transaksi di akun ini';
  @override String get noAccountTransactions => 'Pemasukan, pengeluaran, dan transfer akun ini akan tampil di sini.';
  @override String get accountNotFound => 'Akun tidak ditemukan.';
  @override String get archive => 'Arsipkan';
  @override String get archived => 'Diarsipkan';
  @override String get archivedAccounts => 'Akun diarsipkan';
  @override String get archiveAccount => 'Arsipkan akun';
  @override String get unarchiveAccount => 'Pulihkan akun';
  @override String archiveAccountQ(String name) => 'Arsipkan "$name"?';
  @override String get archiveAccountMsg => 'Akun disembunyikan dari pilihan dan total, serta tidak bisa menerima transaksi baru. Riwayat tetap tersimpan dan bisa dipulihkan kapan saja.';
  @override String get accountArchived => 'Akun diarsipkan.';
  @override String get accountUnarchived => 'Akun dipulihkan.';
  @override String get archivedAccountNote => 'Akun ini diarsipkan. Tidak dihitung dalam total dan tidak bisa menerima transaksi baru.';
  @override String get noActiveAccounts => 'Semua akun diarsipkan';
  @override String get noActiveAccountsMsg => 'Pulihkan akun yang diarsipkan atau tambah akun baru.';
  @override String exchangeRateLabel(String from, String to) => 'Kurs (1 $from = ? $to)';
  @override String get vRateRequired => 'Isi kurs';
  @override String get duplicateTransferQ => 'Mungkin dobel';
  @override String get duplicateTransferMsg => 'Transfer yang sama persis (akun, jumlah, dan tanggal sama) baru saja disimpan beberapa menit lalu. Simpan lagi?';
  @override String get saveAnyway => 'Tetap simpan';
  @override String get errAccountArchived => 'Akun ini diarsipkan. Pulihkan dulu untuk menambah transaksi.';

  // Errors
  @override String get errNetwork => 'Koneksi bermasalah. Periksa internet lalu coba lagi.';
  @override String get errInvalidCredentials => 'Email atau kata sandi salah.';
  @override String get errEmailNotConfirmed => 'Konfirmasi emailmu dulu. Cek kotak masuk.';
  @override String get errUserExists => 'Email ini sudah terdaftar.';
  @override String get errWeakPassword => 'Kata sandi terlalu lemah. Gunakan minimal 8 karakter berisi huruf dan angka.';
  @override String get errSamePassword => 'Kata sandi baru harus berbeda dari yang sekarang.';
  @override String get errRateLimit => 'Terlalu banyak percobaan. Tunggu beberapa menit.';
  @override String get errInvalidEmail => 'Masukkan alamat email yang valid.';
  @override String get errSessionExpired => 'Sesi kamu sudah berakhir. Silakan masuk lagi.';
  @override String get errProviderDisabled => 'Metode masuk ini belum diaktifkan.';
  @override String get errSaveFailed => 'Gagal menyimpan perubahan. Coba lagi.';
  @override String errUploadFailed(String msg) => 'Upload gagal: $msg';
  @override String get errGeneric => 'Terjadi kesalahan. Coba lagi.';
  @override String get errNotSignedIn => 'Kamu belum masuk.';
  @override String get errWrongCurrentPassword => 'Kata sandi saat ini salah.';
  @override String get errNoBackend => 'Supabase belum diatur untuk build ini.';

  // Validation
  @override String isRequired(String field) => '$field wajib diisi';
  @override String get vEmailRequired => 'Email wajib diisi';
  @override String get vEmailInvalid => 'Masukkan email yang valid';
  @override String get vPasswordRequired => 'Kata sandi wajib diisi';
  @override String get vPasswordMin => 'Minimal 8 karakter';
  @override String get vPasswordMix => 'Harus berisi minimal satu huruf dan satu angka';
  @override String get vPasswordsMismatch => 'Kata sandi tidak sama';
  @override String get vFullName => 'Masukkan nama lengkapmu';
  @override String get vNameTooLong => 'Nama terlalu panjang';
  @override String get vSelectCountry => 'Pilih negaramu';
  @override String get vSelectCurrency => 'Pilih mata uang';
}

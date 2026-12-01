import 'package:flutter/material.dart';

import 'widgets/transaction_form.dart';

class AddExpensePage extends StatelessWidget {
  const AddExpensePage({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionForm(kind: TransactionKind.expense);
}

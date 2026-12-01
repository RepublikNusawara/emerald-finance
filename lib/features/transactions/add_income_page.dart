import 'package:flutter/material.dart';

import 'widgets/transaction_form.dart';

class AddIncomePage extends StatelessWidget {
  const AddIncomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionForm(kind: TransactionKind.income);
}

import 'package:flutter/material.dart';

import '../finance/data/models.dart';
import 'widgets/transaction_form.dart';

class AddIncomePage extends StatelessWidget {
  const AddIncomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionForm(kind: TxnType.income);
}

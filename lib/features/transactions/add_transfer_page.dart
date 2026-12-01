import 'package:flutter/material.dart';

import '../finance/data/models.dart';
import 'widgets/transaction_form.dart';

class AddTransferPage extends StatelessWidget {
  const AddTransferPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionForm(kind: TxnType.transfer);
}

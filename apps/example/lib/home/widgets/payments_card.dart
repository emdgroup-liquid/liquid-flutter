import 'package:material_ui/material_ui.dart';
import 'package:liquid/home/payment_data.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomePaymentsCard extends StatelessWidget {
  const HomePaymentsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return LdCard(
      child: LdAutoSpace(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LdText.h('Payments', lineHeight: 1),
                  LdMute(child: LdText.ls('Manage your payments')),
                ],
              ),
              Spacer(),
              LdButton(trailing: Icon(LucideIcons.arrowDown), onPressed: () {}, child: Text('Export')),
            ],
          ),
          LdDataTable<HomePayment, String>.fromList(
            rows: homePayments,
            columns: [
              LdDataTableColumn<HomePayment>(
                name: 'status',
                header: (context) => const Text('Status'),
                cell: (context, row) => switch (row.status) {
                  PaymentStatus.paid => const LdTag(child: Text('Paid')),
                  PaymentStatus.due => LdTag.error(child: const Text('Due')),
                  PaymentStatus.sent => LdTag.success(child: const Text('Sent')),
                },
              ),
              LdDataTableColumn<HomePayment>(
                name: 'date',
                header: (context) => const Text('Date'),
                cell: (context, row) => LdText.ps(row.reference),
              ),
              LdDataTableColumn<HomePayment>(
                name: 'amount',
                header: (context) => const Text('Amount'),
                cell: (context, row) => LdText.ps(row.amount.toString()),
                alignment: Alignment.centerRight,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

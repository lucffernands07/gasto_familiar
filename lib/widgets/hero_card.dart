import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/backup_service.dart';

class HeroCard extends StatefulWidget {
  final bool mostrarSaldo;
  final VoidCallback onToggleVisibility;
  final DateTime mesSelecionado;
  final VoidCallback? onTapSaldoFamilia;
  final VoidCallback? onTapReceitas;
  final VoidCallback? onTapGastos;
  final VoidCallback? onTapDespesasPendentes;
  final VoidCallback? onTapVale;

  const HeroCard({
    super.key,
    required this.mostrarSaldo,
    required this.onToggleVisibility,
    required this.mesSelecionado,
    this.onTapSaldoFamilia,
    this.onTapReceitas,
    this.onTapGastos,
    this.onTapDespesasPendentes,
    this.onTapVale,
  });

  @override
  State<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<HeroCard> {
  String _greetingName = 'Usuário';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _carregarNomeGreeting();
  }

  Future<void> _carregarNomeGreeting() async {
    final nome = await FamilyService().getGreetingName();
    if (mounted) {
      setState(() {
        _greetingName = nome;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final familyId = user?.uid ?? 'familia_default';
    final String chaveMes =
        '${widget.mesSelecionado.year}_${widget.mesSelecionado.month.toString().padLeft(2, '0')}';

    final agora = DateTime.now();
    final bool ehMesAtual = widget.mesSelecionado.year == agora.year &&
        widget.mesSelecionado.month == agora.month;

    final List<Color> coresGradiente = ehMesAtual
        ? [const Color(0xFFFFCBDD), const Color(0xFFFFF3E0)]
        : [const Color(0xFF4A4A4A), const Color(0xFF888888)];

    final Color corTextoSecundario =
        ehMesAtual ? const Color(0xFF666666) : Colors.white70;
    final Color corTextoPrincipal =
        ehMesAtual ? const Color(0xFF333333) : Colors.white;
    final Color corValorPrincipal =
        ehMesAtual ? const Color(0xFF222222) : Colors.white;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .snapshots(),
      builder: (context, familySnapshot) {
        double saldoFamiliaMes = 0.0;

        if (familySnapshot.hasData && familySnapshot.data!.exists) {
          final data = familySnapshot.data!.data() as Map<String, dynamic>?;
          if (data != null && data['saldosMensais'] != null) {
            final Map<String, dynamic> saldosMensais = data['saldosMensais'];
            saldoFamiliaMes = (saldosMensais[chaveMes] ?? 0.0).toDouble();
          }
        }

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('families')
              .doc(familyId)
              .collection('transactions')
              .snapshots(),
          builder: (context, txSnapshot) {
            double receitasEfetivas = 0.0;
            double gastosEfetivos = 0.0;
            double receitasPrevias = 0.0;
            double gastosPrevios = 0.0;
            double despesasPendentes = 0.0;

            double receitasValeEfetivas = 0.0;
            double gastosValeEfetivos = 0.0;
            double receitasValePrevistas = 0.0;
            double gastosValePrevistos = 0.0;

            if (txSnapshot.hasData) {
              for (var doc in txSnapshot.data!.docs) {
                final data = doc.data() as Map<String, dynamic>;

                if (data['createdAt'] != null) {
                  final Timestamp timestamp = data['createdAt'];
                  final DateTime dataTx = timestamp.toDate();

                  if (dataTx.year != widget.mesSelecionado.year ||
                      dataTx.month != widget.mesSelecionado.month) {
                    continue;
                  }
                }

                final amount = (data['valor'] ?? 0.0).toDouble();
                final tipo = data['tipo'] ?? 'despesa';
                final status = data['status'] ??
                    (tipo == 'receita' ? 'Recebido' : 'Pago');
                final bool isVale =
                    (data['isVale'] == true) || (status == 'Vale');

                if (tipo == 'receita') {
                  if (status == 'Recebido') {
                    receitasEfetivas += amount;
                    if (isVale) {
                      receitasValeEfetivas += amount;
                      receitasValePrevistas += amount;
                    } else {
                      receitasPrevias += amount;
                    }
                  } else if (status == 'Pendente') {
                    if (isVale) {
                      receitasValePrevistas += amount;
                    } else {
                      receitasPrevias += amount;
                    }
                  } else if (status == 'Vale') {
                    receitasValePrevistas += amount;
                  }
                } else {
                  if (status == 'Pago') {
                    gastosEfetivos += amount;
                    if (isVale) {
                      gastosValeEfetivos += amount;
                      gastosValePrevistos += amount;
                    } else {
                      gastosPrevios += amount;
                    }
                  } else if (status == 'Pendente') {
                    despesasPendentes += amount;
                    if (isVale) {
                      gastosValePrevistos += amount;
                    } else {
                      gastosPrevios += amount;
                    }
                  } else if (status == 'Vale') {
                    gastosValePrevistos += amount;
                  }
                }
              }
            }

            final double saldoVale = receitasValeEfetivas - gastosValeEfetivos;
            final double saldoValePrevisto =
                receitasValePrevistas - gastosValePrevistos;
            final saldoTotal = receitasEfetivas - gastosEfetivos;
            final saldoPrevio = receitasPrevias - gastosPrevios;

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: coresGradiente,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Olá, $_greetingName!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: corTextoPrincipal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ehMesAtual
                        ? 'Resumo deste mês'
                        : 'Resumo do mês selecionado',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: corTextoSecundario,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'Saldos Totais:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: corTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.mostrarSaldo
                                  ? 'R\$ ${saldoTotal.toStringAsFixed(2).replaceFirst('.', ',')}'
                                  : 'R\$ ••••••',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: corValorPrincipal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: widget.onToggleVisibility,
                              child: Icon(
                                widget.mostrarSaldo
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 22,
                                color: corTextoSecundario,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.mostrarSaldo
                              ? 'Saldo previsto: R\$ ${saldoPrevio.toStringAsFixed(2).replaceFirst('.', ',')}'
                              : 'Saldo previsto: R\$ ••••••',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                            color: corTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  GestureDetector(
                    onTap: widget.onTapSaldoFamilia,
                    child: _buildItemCard(
                      'Saldo Família',
                      widget.mostrarSaldo
                          ? 'R\$ ${saldoFamiliaMes.toStringAsFixed(2).replaceFirst('.', ',')}'
                          : 'R\$ ••••••',
                      const Color(0xFF80DEEA),
                      Icons.people_outline,
                    ),
                  ),
                  const SizedBox(height: 10),

                  GestureDetector(
                    onTap: widget.onTapReceitas,
                    child: _buildItemCard(
                      'Receitas (Recebidas)',
                      widget.mostrarSaldo
                          ? 'R\$ ${receitasEfetivas.toStringAsFixed(2).replaceFirst('.', ',')}'
                          : 'R\$ ••••••',
                      const Color(0xFFA8E6CF),
                      Icons.arrow_upward_rounded,
                      subTextoPrevisto: widget.mostrarSaldo
                          ? '(Previsto: R\$ ${receitasPrevias.toStringAsFixed(2).replaceFirst('.', ',')})'
                          : '(Previsto: R\$ ••••••)',
                    ),
                  ),
                  const SizedBox(height: 10),

                  GestureDetector(
                    onTap: widget.onTapGastos,
                    child: _buildItemCard(
                      'Gastos (Pagos)',
                      widget.mostrarSaldo
                          ? 'R\$ ${gastosEfetivos.toStringAsFixed(2).replaceFirst('.', ',')}'
                          : 'R\$ ••••••',
                      const Color(0xFFFF8B94),
                      Icons.arrow_downward_rounded,
                      subTextoPrevisto: widget.mostrarSaldo
                          ? '(Previsto: R\$ ${gastosPrevios.toStringAsFixed(2).replaceFirst('.', ',')})'
                          : '(Previsto: R\$ ••••••)',
                    ),
                  ),
                  const SizedBox(height: 10),

                  GestureDetector(
                    onTap: widget.onTapDespesasPendentes,
                    child: _buildItemCard(
                      'Despesas (A pagar)',
                      widget.mostrarSaldo
                          ? 'R\$ ${despesasPendentes.toStringAsFixed(2).replaceFirst('.', ',')}'
                          : 'R\$ ••••••',
                      Colors.orange.shade400,
                      Icons.schedule_rounded,
                    ),
                  ),
                  const SizedBox(height: 10),

                  GestureDetector(
                    onTap: widget.onTapVale,
                    child: _buildItemCard(
                      'Vale (Saldo)',
                      widget.mostrarSaldo
                          ? 'R\$ ${saldoVale.toStringAsFixed(2).replaceFirst('.', ',')}'
                          : 'R\$ ••••••',
                      Colors.purple,
                      null,
                      customIconText: '20',
                      subTextoPrevisto: widget.mostrarSaldo
                          ? '(Previsto: R\$ ${saldoValePrevisto.toStringAsFixed(2).replaceFirst('.', ',')})'
                          : '(Previsto: R\$ ••••••)',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildItemCard(
    String titulo,
    String valor,
    Color corIcone,
    IconData? icone, {
    String? subTextoPrevisto,
    String? customIconText,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: corIcone, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: customIconText != null
                ? Text(
                    customIconText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  )
                : Icon(icone, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      valor,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF222222),
                      ),
                    ),
                    if (subTextoPrevisto != null) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          subTextoPrevisto,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                            color: Color(0xFF777777),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
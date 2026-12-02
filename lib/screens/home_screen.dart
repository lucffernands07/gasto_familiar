import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/backup_service.dart';
import '../widgets/custom_drawer.dart';
import '../widgets/hero_card.dart';
import '../widgets/planilha_view.dart';
import '../widgets/home_top_bar.dart';
import '../widgets/month_navigation_bar.dart';
import '../widgets/terms_dialog.dart';
import '../widgets/calculadora_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _mostrarSaldo = true;
  bool _isDarkMode = false;
  DateTime _mesSelecionado = DateTime.now();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  String _familyId = 'familia_default';
  String _appTitle = 'Meus Gastos';

  @override
  void initState() {
    super.initState();
    _carregarDadosIniciais();
  }

  Future<void> _carregarDadosIniciais() async {
    final activeId = await FamilyService().getActiveFamilyId();
    final title = await FamilyService().getAppTitle();

    final prefs = await SharedPreferences.getInstance();
    final darkModeSaved = prefs.getBool('is_dark_mode') ?? false;

    setState(() {
      _familyId = activeId;
      _appTitle = title;
      _isDarkMode = darkModeSaved;
    });

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        TermsDialog.verificarEExibir(context, _isDarkMode, () {
          setState(() {});
        });
      });
    }
  }

  Future<void> _alternarTema(bool value) async {
    setState(() {
      _isDarkMode = value;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', value);
  }

  void _mudarMes(int direcao) {
    setState(() {
      _mesSelecionado = DateTime(
        _mesSelecionado.year,
        _mesSelecionado.month + direcao,
        1,
      );
    });
  }

  String _formatarCentavosBr(String digitos) {
    final String limpo = digitos.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return '';
    final int centavos = int.parse(limpo);
    final String parteInteira = (centavos ~/ 100).toString();
    final String centavosStr = (centavos % 100).toString().padLeft(2, '0');

    final StringBuffer inteiroFormatado = StringBuffer();
    for (int i = 0; i < parteInteira.length; i++) {
      if (i > 0 && (parteInteira.length - i) % 3 == 0) {
        inteiroFormatado.write('.');
      }
      inteiroFormatado.write(parteInteira[i]);
    }

    return '${inteiroFormatado.toString()},$centavosStr';
  }

  double _parseValorFormatado(String texto) {
    final String limpo = texto.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return 0.0;
    return int.parse(limpo) / 100.0;
  }

  List<TextInputFormatter> _formatadoresValorMoeda() {
    return [
      FilteringTextInputFormatter.digitsOnly,
      TextInputFormatter.withFunction((oldValue, newValue) {
        final String textoFormatado = _formatarCentavosBr(newValue.text);
        return TextEditingValue(
          text: textoFormatado,
          selection: TextSelection.collapsed(offset: textoFormatado.length),
        );
      }),
    ];
  }

  void _normalizarValorDaCalculadora(TextEditingController controller) {
    final String raw = controller.text.trim();
    if (raw.isEmpty) return;

    final double? parsed = double.tryParse(raw.replaceAll(',', '.'));
    if (parsed != null) {
      final int centavos = (parsed * 100).round();
      final String formatado =
          centavos > 0 ? _formatarCentavosBr(centavos.toString()) : '';
      controller.value = TextEditingValue(
        text: formatado,
        selection: TextSelection.collapsed(offset: formatado.length),
      );
    } else {
      final String formatado = _formatarCentavosBr(raw);
      controller.value = TextEditingValue(
        text: formatado,
        selection: TextSelection.collapsed(offset: formatado.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userPhoto = user?.photoURL;
    final fallbackLetter = user?.email != null && user!.email!.isNotEmpty
        ? user.email![0].toUpperCase()
        : 'U';

    final Color backgroundColor =
        _isDarkMode ? const Color(0xFF121212) : const Color(0xFFFAF6EE);
    final Color textColor =
        _isDarkMode ? Colors.white : const Color(0xFF333333);
    final Color titleColor =
        _isDarkMode ? Colors.white70 : const Color(0xFF4A4A4A);

    return Scaffold(
      backgroundColor: backgroundColor,
      drawer: CustomDrawer(
        onFamilyChanged: _carregarDadosIniciais,
        isDarkMode: _isDarkMode,
        onThemeChanged: _alternarTema,
      ),
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity! < 0) {
            _mudarMes(1);
          } else if (details.primaryVelocity! > 0) {
            _mudarMes(-1);
          }
        },
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding:
                const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeTopBar(
                  appTitle: _appTitle,
                  photoUrl: userPhoto,
                  fallbackLetter: fallbackLetter,
                  titleColor: titleColor,
                  iconColor: textColor,
                ),
                const SizedBox(height: 12),
                MonthNavigationBar(
                  mesSelecionado: _mesSelecionado,
                  textColor: textColor,
                  isDarkMode: _isDarkMode,
                  onMudarMes: _mudarMes,
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.08, 0.0),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeInOut,
                        )),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    key: ValueKey<String>(
                        '${_mesSelecionado.year}-${_mesSelecionado.month}'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HeroCard(
                        mostrarSaldo: _mostrarSaldo,
                        onToggleVisibility: () =>
                            setState(() => _mostrarSaldo = !_mostrarSaldo),
                        mesSelecionado: _mesSelecionado,
                        onTapSaldoFamilia: () =>
                            _mostrarDialogAtualizarSaldoFamilia(context),
                        onTapReceitas: () => _mostrarDialogLancarTransacao(
                            context,
                            tipoInicial: 'receita'),
                        onTapGastos: () => _mostrarDialogLancarTransacao(
                            context,
                            tipoInicial: 'despesa'),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Transações do Mês',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textColor),
                      ),
                      const SizedBox(height: 12),
                      PlanilhaView(
                        familyId: _familyId,
                        mostrarSaldo: _mostrarSaldo,
                        mesSelecionado: _mesSelecionado,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _buildFloatingButton(context),
    );
  }

  void _mostrarDialogAtualizarSaldoFamilia(BuildContext context) {
    final saldoController = TextEditingController();
    final String chaveMes =
        '${_mesSelecionado.year}_${_mesSelecionado.month.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor:
            _isDarkMode ? const Color(0xFF1E1E1E) : const Color(0xFFFAF6EE),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Saldo Família (${_mesSelecionado.month}/${_mesSelecionado.year})',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _isDarkMode ? Colors.white : Colors.black87),
        ),
        content: TextField(
          controller: saldoController,
          keyboardType: TextInputType.number,
          inputFormatters: _formatadoresValorMoeda(),
          style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            labelText: 'Saldo Família deste Mês (R\$)',
            labelStyle: TextStyle(
                color: _isDarkMode ? Colors.white70 : Colors.black54),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final novoSaldo = _parseValorFormatado(saldoController.text);
              await _db.collection('families').doc(_familyId).set({
                'saldosMensais': {chaveMes: novoSaldo},
                'updatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));

              if (context.mounted) Navigator.pop(context);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4E6F1)),
            child: const Text('Salvar',
                style: TextStyle(color: Color(0xFF2C3E50))),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingButton(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ElevatedButton(
        onPressed: () => _mostrarDialogLancarTransacao(context),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFD4E6F1),
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.add, color: Color(0xFF2C3E50), size: 22),
            SizedBox(width: 6),
            Text('Lançar',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2C3E50))),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogLancarTransacao(BuildContext context,
      {String tipoInicial = 'receita'}) async {
    Set<String> categoriasExistentes = {};
    Set<String> descricoesExistentes = {};

    try {
      final txSnapshot = await _db
          .collection('families')
          .doc(_familyId)
          .collection('transactions')
          .get();
      for (var doc in txSnapshot.docs) {
        final data = doc.data();
        if (data['categoria'] != null) {
          categoriasExistentes.add(data['categoria'].toString());
        }
        if (data['descricao'] != null) {
          descricoesExistentes.add(data['descricao'].toString());
        }
      }
    } catch (_) {}

    final valorController = TextEditingController();
    final descricaoController = TextEditingController();
    final categoriaController = TextEditingController();

    String tipoSelecionado = tipoInicial;
    String statusSelecionado =
        tipoInicial == 'receita' ? 'Recebido' : 'Pago';
    bool isValeSelecionado = false;

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor:
              _isDarkMode ? const Color(0xFF1E1E1E) : const Color(0xFFFAF6EE),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Nova Transação',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _isDarkMode ? Colors.white : Colors.black87),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Receita'),
                      selected: tipoSelecionado == 'receita',
                      selectedColor: const Color(0xFFA8E6CF),
                      onSelected: (selected) {
                        if (!selected) return;
                        setStateDialog(() {
                          tipoSelecionado = 'receita';
                          statusSelecionado = 'Recebido';
                          categoriaController.clear();
                        });
                      },
                    ),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: const Text('Despesa'),
                      selected: tipoSelecionado == 'despesa',
                      selectedColor: const Color(0xFFFF8B94),
                      onSelected: (selected) {
                        if (!selected) return;
                        setStateDialog(() {
                          tipoSelecionado = 'despesa';
                          statusSelecionado = 'Pago';
                          categoriaController.clear();
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Autocomplete<String>(
                  optionsBuilder: (TextEditingValue textEditingValue) {
                    if (textEditingValue.text == '') return categoriasExistentes;
                    return categoriasExistentes.where((String option) => option
                        .toLowerCase()
                        .contains(textEditingValue.text.toLowerCase()));
                  },
                  onSelected: (selection) => categoriaController.text = selection,
                  fieldViewBuilder:
                      (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: (val) => categoriaController.text = val,
                      style: TextStyle(
                          color: _isDarkMode ? Colors.white : Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Nome da Coluna / Categoria',
                        labelStyle: TextStyle(
                            color: _isDarkMode
                                ? Colors.white70
                                : Colors.black54),
                        border: const OutlineInputBorder(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Autocomplete<String>(
                  optionsBuilder: (TextEditingValue textEditingValue) {
                    if (textEditingValue.text == '') return descricoesExistentes;
                    return descricoesExistentes.where((String option) => option
                        .toLowerCase()
                        .contains(textEditingValue.text.toLowerCase()));
                  },
                  onSelected: (selection) => descricaoController.text = selection,
                  fieldViewBuilder:
                      (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: (val) => descricaoController.text = val,
                      style: TextStyle(
                          color: _isDarkMode ? Colors.white : Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Descrição (Ex: Salário / Luz)',
                        labelStyle: TextStyle(
                            color: _isDarkMode
                                ? Colors.white70
                                : Colors.black54),
                        border: const OutlineInputBorder(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valorController,
                  keyboardType: TextInputType.number,
                  inputFormatters: _formatadoresValorMoeda(),
                  style: TextStyle(
                      color: _isDarkMode ? Colors.white : Colors.black87),
                  decoration: InputDecoration(
                    labelText: 'Valor (R\$)',
                    labelStyle: TextStyle(
                        color: _isDarkMode ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: ['Recebido', 'Pago', 'Pendente', 'Vale']
                          .contains(statusSelecionado)
                      ? statusSelecionado
                      : (tipoSelecionado == 'receita' ? 'Recebido' : 'Pago'),
                  dropdownColor:
                      _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
                  style: TextStyle(
                      color: _isDarkMode ? Colors.white : Colors.black87),
                  decoration: InputDecoration(
                    labelText: 'Status',
                    labelStyle: TextStyle(
                        color: _isDarkMode ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(),
                  ),
                  items: tipoSelecionado == 'receita'
                      ? const [
                          DropdownMenuItem(
                              value: 'Recebido', child: Text('Recebido')),
                          DropdownMenuItem(
                              value: 'Pendente', child: Text('Pendente')),
                          DropdownMenuItem(value: 'Vale', child: Text('Vale')),
                        ]
                      : const [
                          DropdownMenuItem(value: 'Pago', child: Text('Pago')),
                          DropdownMenuItem(
                              value: 'Pendente', child: Text('Pendente')),
                          DropdownMenuItem(value: 'Vale', child: Text('Vale')),
                        ],
                  onChanged: (val) {
                    if (val != null) {
                      setStateDialog(() {
                        statusSelecionado = val;
                        if (val == 'Vale') isValeSelecionado = true;
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  title: Text(
                    'Incluir no cálculo de Vale',
                    style: TextStyle(
                        fontSize: 14,
                        color: _isDarkMode ? Colors.white : Colors.black87),
                  ),
                  value: isValeSelecionado,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (val) {
                    if (val != null) {
                      setStateDialog(() => isValeSelecionado = val);
                    }
                  },
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            Container(
              decoration: BoxDecoration(
                color: _isDarkMode
                    ? const Color(0xFF2C2C2C)
                    : const Color(0xFFEFEBE4),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(Icons.calculate_outlined,
                    color:
                        _isDarkMode ? Colors.white70 : const Color(0xFF333333),
                    size: 22),
                tooltip: 'Calculadora',
                onPressed: () {
                  CalculadoraDialog.mostrar(
                      context, valorController, _isDarkMode);
                  Future.microtask(
                      () => _normalizarValorDaCalculadora(valorController));
                },
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final valor = _parseValorFormatado(valorController.text);
                    final descricao = descricaoController.text.trim();
                    final categoria = categoriaController.text.trim();

                    if (valor > 0) {
                      final transId = _db
                          .collection('families')
                          .doc(_familyId)
                          .collection('transactions')
                          .doc()
                          .id;
                      final agora = DateTime.now();
                      final ultimoDiaDoMes = DateTime(
                          _mesSelecionado.year, _mesSelecionado.month + 1, 0)
                          .day;
                      final diaApropriado = agora.day > ultimoDiaDoMes
                          ? ultimoDiaDoMes
                          : agora.day;

                      final dataParaSalvar = DateTime(
                        _mesSelecionado.year,
                        _mesSelecionado.month,
                        diaApropriado,
                        agora.hour,
                        agora.minute,
                        agora.second,
                      );

                      await _db
                          .collection('families')
                          .doc(_familyId)
                          .collection('transactions')
                          .doc(transId)
                          .set({
                        'categoria': categoria.isNotEmpty
                            ? categoria
                            : (tipoSelecionado == 'receita'
                                ? 'Receita'
                                : 'Despesas'),
                        'descricao': descricao.isNotEmpty
                            ? descricao
                            : (tipoSelecionado == 'receita'
                                ? 'Receita'
                                : 'Despesa'),
                        'valor': valor,
                        'tipo': tipoSelecionado,
                        'status': statusSelecionado,
                        'isVale':
                            statusSelecionado == 'Vale' ? true : isValeSelecionado,
                        'createdAt': Timestamp.fromDate(dataParaSalvar),
                      });

                      if (context.mounted) Navigator.pop(context);
                      setState(() {});
                    }
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4E6F1)),
                  child: const Text('Salvar',
                      style: TextStyle(color: Color(0xFF2C3E50))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'post_model.dart';
import 'social_service.dart';
import 'social_screen.dart';

class CommentsSheet extends StatefulWidget {
  final PostModel post;
  final Function(CommentModel) onCommentAdded;

  const CommentsSheet({super.key, required this.post, required this.onCommentAdded});

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();
  late List<CommentModel> _comments;

  @override
  void initState() {
    super.initState();
    _comments = SocialService.getDummyComments(widget.post.id);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sendComment() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;

    final comment = CommentModel(
      id: 'new_${DateTime.now().millisecondsSinceEpoch}',
      userId: 'me',
      userName: 'Me',
      text: text,
      createdAt: DateTime.now(),
    );

    setState(() => _comments.insert(0, comment));
    widget.onCommentAdded(comment);

    _ctrl.clear();
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.grey300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Title
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Comments (${widget.post.commentCount})',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.grey500),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, color: AppColors.grey200),

            // Comments list
            Expanded(
              child: _comments.isEmpty
                  ? const Center(
                      child: Text(
                        'No comments yet. Be the first!',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      itemCount: _comments.length,
                      itemBuilder: (_, i) => _CommentTile(comment: _comments[i]),
                    ),
            ),

            // Input
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.grey200)),
              ),
              padding: const EdgeInsets.only(left: 14, right: 14, top: 8, bottom: 10),
              child: Row(
                children: [
                  const SocialUserAvatar(name: 'Me', photoUrl: null, size: 32),
                  const SizedBox(width: 10),

                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      focusNode: _focus,
                      maxLines: 3,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendComment(),
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                      decoration: InputDecoration(
                        hintText: 'Write a comment...',
                        hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.primaryMint, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.primary, width: 2),
                        ),
                        filled: true,
                        fillColor: AppColors.grey100,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  GestureDetector(
                    onTap: _sendComment,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send_rounded, color: AppColors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final CommentModel comment;

  const _CommentTile({required this.comment});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SocialUserAvatar(
            name: comment.userName,
            photoUrl: comment.userPhotoUrl,
            size: 32,
          ),
          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: BoxDecoration(
                    color: AppColors.grey100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comment.userName,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        comment.text,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey700, height: 1.4),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 3),

                Row(
                  children: [
                    Text(
                      comment.timeAgo,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: AppColors.grey500),
                    ),
                    const SizedBox(width: 12),
                    const Text('Like', style: TextStyle(fontSize: 10)),
                    const SizedBox(width: 12),
                    const Text('Reply', style: TextStyle(fontSize: 10)),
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